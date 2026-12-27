//! Puente nativo y orientado a eventos entre KWin 6 (Wayland) y WindowService.qml.
//!
//! Usa `org.kde.kwin.Scripting` + `callDBus` para reportar ventanas abiertas en tiempo real
//! (sin polling) y ejecutar acciones (activar, minimizar, cerrar). Se limpia por completo
//! al recibir EOF en stdin, SIGTERM, SIGINT, error de tubería en stdout o el comando `quit`.

mod obs;
mod telemetry;
mod tiling;

use std::collections::HashSet;
use std::ffi::CString;
use std::fs;
use std::io::{self, Read, Write};
use std::os::fd::{AsFd, AsRawFd, BorrowedFd, FromRawFd, OwnedFd};
use std::path::{Path, PathBuf};
use std::process::ExitCode;
use std::sync::atomic::{AtomicBool, AtomicI32, AtomicU64, Ordering};
use std::sync::{Arc, Mutex};
use std::time::Duration;

use async_io::{Async, Timer};
use futures_lite::stream::StreamExt;
use futures_lite::future;
use serde::Deserialize;
use serde_json::{Value, json};
use zbus::fdo::{DBusProxy, RequestNameFlags};
use zbus::message::Type as MessageType;
use zbus::names::{InterfaceName, WellKnownName};
use zbus::zvariant::{ObjectPath, OwnedValue};
use zbus::{Connection, MatchRule, MessageStream, connection, interface};

const DBUS_NAME: &str = "org.kde.miShellKDE.Windows";
const DBUS_PATH: &str = "/Windows";
const WATCHER_SCRIPT_NAME: &str = "mi-shell-kde-windows";

const KWIN_BUS_NAME: &str = "org.kde.KWin";
const KWIN_SCRIPTING_PATH: &str = "/Scripting";
const KWIN_SCRIPTING_IFACE: &str = "org.kde.kwin.Scripting";
const KWIN_VDM_PATH: &str = "/VirtualDesktopManager";
const KWIN_VDM_IFACE: &str = "org.kde.KWin.VirtualDesktopManager";
const DBUS_PROPS_IFACE: &str = "org.freedesktop.DBus.Properties";

const DBUS_CALL_TIMEOUT: Duration = Duration::from_millis(1500);
const ACTION_CLEANUP_DELAY: Duration = Duration::from_millis(300);
const DESKTOPS_RETRY_DELAY: Duration = Duration::from_millis(2000);
const TELEMETRY_INITIAL_DELAY: Duration = Duration::from_millis(250);
const TELEMETRY_INTERVAL: Duration = Duration::from_secs(2);

const WATCHER_JS: &str = r#"(function () {
    const connected = ({});

    function isTaskbarWindow(w) {
        if (!w || w.specialWindow || w.skipTaskbar)
            return false;
        if (w.normalWindow)
            return true;
        return Boolean(w.caption && String(w.caption).length > 0);
    }

    function snapshot() {
        const list = workspace.windowList();
        const out = [];
        for (let i = 0; i < list.length; i++) {
            const w = list[i];
            if (!isTaskbarWindow(w))
                continue;
            const id = String(w.internalId || "");
            if (!id)
                continue;
            out.push({
                id: id,
                title: String(w.caption || ""),
                resourceClass: String(w.resourceClass || ""),
                resourceName: String(w.resourceName || ""),
                desktopFileName: String(w.desktopFileName || ""),
                active: Boolean(w.active),
                minimized: Boolean(w.minimized),
                pid: Number(w.pid || 0)
            });
        }
        callDBus("org.kde.miShellKDE.Windows", "/Windows", "org.kde.miShellKDE.Windows", "update", JSON.stringify(out));
    }

    function connectWindow(w) {
        if (!w)
            return;
        const id = String(w.internalId || "");
        if (!id || connected[id])
            return;
        connected[id] = true;

        const signals = [
            "captionChanged",
            "minimizedChanged",
            "desktopFileNameChanged",
            "resourceClassChanged",
            "skipTaskbarChanged",
            "activeChanged"
        ];
        for (let i = 0; i < signals.length; i++) {
            const sig = w[signals[i]];
            if (sig && typeof sig.connect === "function")
                sig.connect(snapshot);
        }
    }

    function onWindowAdded(w) {
        connectWindow(w);
        snapshot();
    }

    function onWindowRemoved(w) {
        if (w) {
            const id = String(w.internalId || "");
            if (id && connected[id])
                delete connected[id];
        }
        snapshot();
    }

    const existing = workspace.windowList();
    for (let i = 0; i < existing.length; i++)
        connectWindow(existing[i]);

    workspace.windowAdded.connect(onWindowAdded);
    workspace.windowRemoved.connect(onWindowRemoved);
    workspace.windowActivated.connect(snapshot);

    snapshot();
})();
"#;

static SIGNAL_WRITE_FD: AtomicI32 = AtomicI32::new(-1);

extern "C" fn handle_signal(_sig: libc::c_int) {
    let fd = SIGNAL_WRITE_FD.load(Ordering::Relaxed);
    if fd >= 0 {
        let byte: [u8; 1] = [1];
        // Solo se usa write(2), que es async-signal-safe.
        unsafe {
            let _ = libc::write(fd, byte.as_ptr().cast(), 1);
        }
    }
}

/// Instala SIGTERM/SIGINT hacia un self-pipe no bloqueante y desactiva SIGPIPE.
fn setup_signals() -> io::Result<OwnedFd> {
    let mut fds = [0 as libc::c_int; 2];
    let rc = unsafe { libc::pipe2(fds.as_mut_ptr(), libc::O_CLOEXEC | libc::O_NONBLOCK) };
    if rc != 0 {
        return Err(io::Error::last_os_error());
    }
    let read_fd = unsafe { OwnedFd::from_raw_fd(fds[0]) };
    let write_fd = fds[1];
    SIGNAL_WRITE_FD.store(write_fd, Ordering::Release);

    unsafe {
        let mut sa: libc::sigaction = std::mem::zeroed();
        sa.sa_sigaction = handle_signal as *const () as usize;
        libc::sigemptyset(&mut sa.sa_mask);
        sa.sa_flags = libc::SA_RESTART;

        if libc::sigaction(libc::SIGTERM, &sa, std::ptr::null_mut()) != 0 {
            return Err(io::Error::last_os_error());
        }
        if libc::sigaction(libc::SIGINT, &sa, std::ptr::null_mut()) != 0 {
            return Err(io::Error::last_os_error());
        }

        // Evita que un BrokenPipe en stdout mate el proceso antes de descargar el script de KWin.
        libc::signal(libc::SIGPIPE, libc::SIG_IGN);
    }

    Ok(read_fd)
}

/// Wrapper de solo lectura sobre fd 0 que no cierra stdin al soltarse.
struct StdinFd;

impl AsFd for StdinFd {
    fn as_fd(&self) -> BorrowedFd<'_> {
        unsafe { BorrowedFd::borrow_raw(libc::STDIN_FILENO) }
    }
}

fn read_raw_fd(fd: libc::c_int, buf: &mut [u8]) -> io::Result<usize> {
    let n = unsafe { libc::read(fd, buf.as_mut_ptr().cast(), buf.len()) };
    if n < 0 {
        Err(io::Error::last_os_error())
    } else {
        Ok(n as usize)
    }
}

/// Crea un directorio temporal único con permisos 0700.
struct TempDir {
    path: PathBuf,
}

impl TempDir {
    fn new(prefix: &str) -> io::Result<Self> {
        let mut template = std::env::temp_dir();
        template.push(format!("{prefix}XXXXXX"));
        let template_str = template
            .to_str()
            .ok_or_else(|| io::Error::new(io::ErrorKind::InvalidInput, "ruta temporal inválida"))?;
        let c_template = CString::new(template_str)
            .map_err(|_| io::Error::new(io::ErrorKind::InvalidInput, "ruta temporal con NUL"))?;
        let raw = c_template.into_raw();
        let res = unsafe { libc::mkdtemp(raw) };
        let c_path = unsafe { CString::from_raw(raw) };
        if res.is_null() {
            return Err(io::Error::last_os_error());
        }
        let path_str = c_path
            .into_string()
            .map_err(|_| io::Error::new(io::ErrorKind::InvalidData, "ruta temporal no UTF-8"))?;
        Ok(Self {
            path: PathBuf::from(path_str),
        })
    }

    fn path(&self) -> &Path {
        &self.path
    }
}

impl Drop for TempDir {
    fn drop(&mut self) {
        let _ = fs::remove_dir_all(&self.path);
    }
}

#[derive(Deserialize)]
struct Command {
    #[serde(default)]
    action: String,
    #[serde(default)]
    id: Option<Value>,
    #[serde(default)]
    host: Option<String>,
    #[serde(default)]
    port: Option<u16>,
    #[serde(default)]
    password: Option<String>,
    #[serde(default)]
    enabled: Option<bool>,
    #[serde(default, alias = "innerGap")]
    inner_gap: Option<i32>,
    #[serde(default, alias = "outerGap")]
    outer_gap: Option<i32>,
    #[serde(default, alias = "masterRatio")]
    master_ratio: Option<f64>,
    #[serde(default, alias = "excludedClasses")]
    excluded_classes: Option<Vec<String>>,
}

struct BridgeState {
    stdout_lock: Mutex<()>,
    closing: AtomicBool,
    tmpdir: TempDir,
    watcher_path: PathBuf,
    tiling_path: PathBuf,
    tiling: Mutex<tiling::TilingState>,
    action_seq: AtomicU64,
    pending_scripts: Mutex<HashSet<String>>,
    /// Escritura al mismo pipe de señales para despertar el apagado desde callbacks o BrokenPipe.
    pid: u32,
}

impl BridgeState {
    fn new(tmpdir: TempDir) -> Self {
        let watcher_path = tmpdir.path().join("watcher.js");
        let tiling_path = tiling::resolve_tiling_script_path(tmpdir.path());
        Self {
            stdout_lock: Mutex::new(()),
            closing: AtomicBool::new(false),
            tmpdir,
            watcher_path,
            tiling_path,
            tiling: Mutex::new(tiling::TilingState::default()),
            action_seq: AtomicU64::new(0),
            pending_scripts: Mutex::new(HashSet::new()),
            pid: std::process::id(),
        }
    }

    fn request_shutdown(&self) {
        let fd = SIGNAL_WRITE_FD.load(Ordering::Relaxed);
        if fd >= 0 {
            let byte: [u8; 1] = [2];
            unsafe {
                let _ = libc::write(fd, byte.as_ptr().cast(), 1);
            }
        }
    }

    fn emit(&self, value: &Value) {
        let Ok(line) = serde_json::to_string(value) else {
            return;
        };
        let Ok(_guard) = self.stdout_lock.lock() else {
            return;
        };
        let mut out = io::stdout().lock();
        if writeln!(out, "{line}").and_then(|()| out.flush()).is_err() {
            self.request_shutdown();
        }
    }

    fn emit_status(&self, available: bool) {
        self.emit(&json!({ "type": "status", "available": available }));
    }

    fn emit_desktops(&self, desktops: Vec<(u32, String, String)>, current: String) {
        let mut sorted = desktops;
        sorted.sort_by_key(|(pos, _, _)| *pos);
        let list: Vec<Value> = sorted
            .into_iter()
            .map(|(position, id, name)| {
                json!({
                    "position": position,
                    "id": id,
                    "name": name,
                })
            })
            .collect();
        self.emit(&json!({
            "type": "desktops",
            "desktops": list,
            "current": current,
        }));
    }

    fn emit_current_desktop(&self, current: String) {
        self.emit(&json!({
            "type": "currentDesktop",
            "current": current,
        }));
    }
}

async fn get_vdm_property_raw(conn: &Connection, property: &str) -> Option<OwnedValue> {
    let reply = with_timeout(conn.call_method(
        Some(KWIN_BUS_NAME),
        KWIN_VDM_PATH,
        Some(DBUS_PROPS_IFACE),
        "Get",
        &(KWIN_VDM_IFACE, property),
    ))
    .await?
    .ok()?;
    reply.body().deserialize().ok()
}

async fn get_vdm_desktops(conn: &Connection) -> Option<Vec<(u32, String, String)>> {
    let val = get_vdm_property_raw(conn, "desktops").await?;
    // KWin 6 declara `a(iss)` en introspección pero envía `a(uss)` en tiempo de ejecución.
    if let Ok(list) = Vec::<(u32, String, String)>::try_from(val.try_clone().ok()?) {
        return Some(list);
    }
    let signed = Vec::<(i32, String, String)>::try_from(val).ok()?;
    Some(
        signed
            .into_iter()
            .map(|(pos, id, name)| (pos.max(0) as u32, id, name))
            .collect(),
    )
}

async fn get_vdm_current(conn: &Connection) -> Option<String> {
    let val = get_vdm_property_raw(conn, "current").await?;
    String::try_from(val).ok()
}

async fn emit_desktops_snapshot(conn: &Connection, state: &BridgeState) -> bool {
    if state.closing.load(Ordering::Acquire) {
        return false;
    }
    let Some(desktops) = get_vdm_desktops(conn).await else {
        return false;
    };
    let current = get_vdm_current(conn).await.unwrap_or_default();
    state.emit_desktops(desktops, current);
    true
}

async fn desktops_loop(conn: Connection, state: Arc<BridgeState>) {
    let mut initial_ok = emit_desktops_snapshot(&conn, &state).await;

    let vdm_iface = InterfaceName::from_static_str(KWIN_VDM_IFACE).ok();
    let vdm_path = ObjectPath::from_static_str(KWIN_VDM_PATH).ok();
    let mut vdm_stream = match (vdm_iface, vdm_path) {
        (Some(iface), Some(path)) => match MatchRule::builder()
            .msg_type(MessageType::Signal)
            .interface(iface)
            .and_then(|b| b.path(path))
            .map(|b| b.build())
        {
            Ok(rule) => MessageStream::for_match_rule(rule, &conn, None).await.ok(),
            Err(_) => None,
        },
        _ => None,
    };

    let owner_stream = match MatchRule::builder()
        .msg_type(MessageType::Signal)
        .sender("org.freedesktop.DBus")
        .and_then(|b| b.interface("org.freedesktop.DBus"))
        .and_then(|b| b.member("NameOwnerChanged"))
        .and_then(|b| b.arg(0, KWIN_BUS_NAME))
        .map(|b| b.build())
    {
        Ok(rule) => MessageStream::for_match_rule(rule, &conn, None).await.ok(),
        Err(_) => None,
    };

    enum Event {
        Vdm(Option<Result<zbus::Message, zbus::Error>>),
        Owner(Option<Result<zbus::Message, zbus::Error>>),
        Retry,
    }

    let mut owner_stream = owner_stream;

    loop {
        if state.closing.load(Ordering::Acquire) {
            return;
        }

        let vdm_fut = async {
            match vdm_stream.as_mut() {
                Some(stream) => Event::Vdm(stream.next().await),
                None => future::pending().await,
            }
        };

        let owner_fut = async {
            match owner_stream.as_mut() {
                Some(stream) => Event::Owner(stream.next().await),
                None => future::pending().await,
            }
        };

        let retry_fut = async {
            if !initial_ok {
                Timer::after(DESKTOPS_RETRY_DELAY).await;
                Event::Retry
            } else {
                future::pending().await
            }
        };

        match future::or(future::or(vdm_fut, owner_fut), retry_fut).await {
            Event::Vdm(Some(Ok(msg))) => {
                let header = msg.header();
                let Some(member) = header.member() else {
                    continue;
                };
                match member.as_str() {
                    "currentChanged" => {
                        if let Ok(current_id) = msg.body().deserialize::<String>() {
                            state.emit_current_desktop(current_id);
                        } else {
                            let _ = emit_desktops_snapshot(&conn, &state).await;
                        }
                    }
                    "desktopCreated"
                    | "desktopRemoved"
                    | "desktopDataChanged"
                    | "countChanged" => {
                        initial_ok = emit_desktops_snapshot(&conn, &state).await;
                    }
                    _ => {}
                }
            }
            Event::Vdm(Some(Err(_))) => continue,
            Event::Vdm(None) => {
                vdm_stream = None;
            }
            Event::Owner(Some(Ok(msg))) => {
                if let Ok((_name, _old_owner, new_owner)) =
                    msg.body().deserialize::<(String, String, String)>()
                    && !new_owner.is_empty()
                {
                    initial_ok = emit_desktops_snapshot(&conn, &state).await;
                }
            }
            Event::Owner(Some(Err(_))) => continue,
            Event::Owner(None) => {
                owner_stream = None;
            }
            Event::Retry => {
                initial_ok = emit_desktops_snapshot(&conn, &state).await;
            }
        }

        if vdm_stream.is_none() && owner_stream.is_none() && initial_ok {
            return;
        }
    }
}

struct WindowsInterface {
    state: Arc<BridgeState>,
}

#[interface(name = "org.kde.miShellKDE.Windows")]
impl WindowsInterface {
    #[zbus(name = "update")]
    fn update(&self, payload: &str) {
        if let Ok(Value::Array(windows)) = serde_json::from_str::<Value>(payload) {
            self.state.emit(&json!({
                "type": "windows",
                "windows": windows,
            }));
        }
    }

    #[zbus(name = "tilingAction")]
    async fn tiling_action(
        &self,
        #[zbus(connection)] conn: &Connection,
        action: &str,
        payload: &str,
    ) {
        if self.state.closing.load(Ordering::Acquire) {
            return;
        }
        let changed = match action.trim() {
            "toggle_float" => {
                if let Ok(mut tiling) = self.state.tiling.lock() {
                    tiling.toggle_floating(payload);
                    true
                } else {
                    false
                }
            }
            "swap_master" => {
                #[derive(Deserialize)]
                struct SwapPayload {
                    active: String,
                    ids: Vec<String>,
                }
                if let Ok(parsed) = serde_json::from_str::<SwapPayload>(payload)
                    && let Ok(mut tiling) = self.state.tiling.lock()
                {
                    tiling.swap_master(&parsed.active, &parsed.ids)
                } else {
                    false
                }
            }
            _ => false,
        };

        if changed {
            reload_tiling_script(conn, &self.state).await;
        }
    }
}

async fn with_timeout<T, F>(fut: F) -> Option<T>
where
    F: std::future::Future<Output = T>,
{
    let work = async { Some(fut.await) };
    let timeout = async {
        Timer::after(DBUS_CALL_TIMEOUT).await;
        None
    };
    future::or(work, timeout).await
}

async fn unload_script(conn: &Connection, script_name: &str) {
    let _ = with_timeout(conn.call_method(
        Some(KWIN_BUS_NAME),
        KWIN_SCRIPTING_PATH,
        Some(KWIN_SCRIPTING_IFACE),
        "unloadScript",
        &(script_name,),
    ))
    .await;
}

async fn load_and_start_script(conn: &Connection, path: &Path, script_name: &str) -> bool {
    let Some(path_str) = path.to_str() else {
        return false;
    };

    let load_res = with_timeout(conn.call_method(
        Some(KWIN_BUS_NAME),
        KWIN_SCRIPTING_PATH,
        Some(KWIN_SCRIPTING_IFACE),
        "loadScript",
        &(path_str, script_name),
    ))
    .await;

    if !matches!(load_res, Some(Ok(_))) {
        return false;
    }

    let start_res = with_timeout(conn.call_method(
        Some(KWIN_BUS_NAME),
        KWIN_SCRIPTING_PATH,
        Some(KWIN_SCRIPTING_IFACE),
        "start",
        &(),
    ))
    .await;

    matches!(start_res, Some(Ok(_)))
}

async fn start_watcher(conn: &Connection, state: &BridgeState) {
    if state.closing.load(Ordering::Acquire) {
        return;
    }
    if fs::write(&state.watcher_path, WATCHER_JS).is_err() {
        state.emit_status(false);
        return;
    }
    unload_script(conn, WATCHER_SCRIPT_NAME).await;
    let ok = load_and_start_script(conn, &state.watcher_path, WATCHER_SCRIPT_NAME).await;
    state.emit_status(ok);
}

async fn reload_tiling_script(conn: &Connection, state: &BridgeState) {
    if state.closing.load(Ordering::Acquire) {
        return;
    }
    unload_script(conn, tiling::TILING_SCRIPT_NAME).await;

    let snapshot = match state.tiling.lock() {
        Ok(guard) => guard.clone(),
        Err(_) => return,
    };

    if !snapshot.enabled {
        tiling::remove_script_file(&state.tiling_path);
        state.emit(&snapshot.status_json());
        return;
    }

    let js = snapshot.build_dwindle_js();
    if tiling::write_script_atomic(&state.tiling_path, &js).is_err() {
        state.emit(&snapshot.status_json());
        return;
    }

    let _ = load_and_start_script(conn, &state.tiling_path, tiling::TILING_SCRIPT_NAME).await;
    state.emit(&snapshot.status_json());
}

fn value_id_to_string(id: Option<&Value>) -> String {
    match id {
        Some(Value::String(s)) => s.clone(),
        Some(Value::Null) | None => String::new(),
        Some(other) => other.to_string(),
    }
}

fn build_action_js(action: &str, win_id: &str) -> Option<String> {
    let id_json = serde_json::to_string(win_id).unwrap_or_else(|_| "\"\"".to_string());
    match action {
        "refresh" => Some(
            r#"(function () {
    const list = workspace.windowList();
    const out = [];
    for (let i = 0; i < list.length; i++) {
        const w = list[i];
        if (!w || w.specialWindow || w.skipTaskbar)
            continue;
        if (!w.normalWindow && !(w.caption && String(w.caption).length > 0))
            continue;
        const id = String(w.internalId || "");
        if (!id)
            continue;
        out.push({
            id: id,
            title: String(w.caption || ""),
            resourceClass: String(w.resourceClass || ""),
            resourceName: String(w.resourceName || ""),
            desktopFileName: String(w.desktopFileName || ""),
            active: Boolean(w.active),
            minimized: Boolean(w.minimized),
            pid: Number(w.pid || 0)
        });
    }
    callDBus("org.kde.miShellKDE.Windows", "/Windows", "org.kde.miShellKDE.Windows", "update", JSON.stringify(out));
})();
"#
            .to_string(),
        ),
        "activate" => Some(format!(
            r#"(function () {{
    const targetId = {id_json};
    const list = workspace.windowList();
    for (let i = 0; i < list.length; i++) {{
        const w = list[i];
        if (String(w.internalId || "") !== targetId)
            continue;
        if (!w.onAllDesktops && w.desktops && w.desktops.length > 0) {{
            const cur = workspace.currentDesktop;
            let onCurrent = false;
            for (let j = 0; j < w.desktops.length; j++) {{
                if (w.desktops[j] === cur) {{
                    onCurrent = true;
                    break;
                }}
            }}
            if (!onCurrent)
                workspace.currentDesktop = w.desktops[0];
        }}
        if (w.minimized)
            w.minimized = false;
        workspace.activeWindow = w;
        break;
    }}
}})();
"#
        )),
        "minimize" => Some(format!(
            r#"(function () {{
    const targetId = {id_json};
    const list = workspace.windowList();
    for (let i = 0; i < list.length; i++) {{
        const w = list[i];
        if (String(w.internalId || "") !== targetId)
            continue;
        w.minimized = true;
        break;
    }}
}})();
"#
        )),
        "close" => Some(format!(
            r#"(function () {{
    const targetId = {id_json};
    const list = workspace.windowList();
    for (let i = 0; i < list.length; i++) {{
        const w = list[i];
        if (String(w.internalId || "") !== targetId)
            continue;
        w.closeWindow();
        break;
    }}
}})();
"#
        )),
        _ => None,
    }
}

async fn run_action_js(conn: &Connection, state: &Arc<BridgeState>, js_code: String) {
    if state.closing.load(Ordering::Acquire) {
        return;
    }
    let seq = state.action_seq.fetch_add(1, Ordering::Relaxed) + 1;
    let script_name = format!("mi-shell-kde-act-{}-{seq}", state.pid);
    let script_path = state.tmpdir.path().join(format!("act-{seq}.js"));

    if fs::write(&script_path, js_code).is_err() {
        return;
    }
    if let Ok(mut pending) = state.pending_scripts.lock() {
        pending.insert(script_name.clone());
    }

    if !load_and_start_script(conn, &script_path, &script_name).await {
        if let Ok(mut pending) = state.pending_scripts.lock() {
            pending.remove(&script_name);
        }
        let _ = fs::remove_file(&script_path);
        return;
    }

    let cleanup_conn = conn.clone();
    let cleanup_state = Arc::clone(state);
    conn.executor()
        .spawn(
            async move {
                Timer::after(ACTION_CLEANUP_DELAY).await;
                if cleanup_state.closing.load(Ordering::Acquire) {
                    return;
                }
                if let Ok(mut pending) = cleanup_state.pending_scripts.lock() {
                    pending.remove(&script_name);
                }
                unload_script(&cleanup_conn, &script_name).await;
                let _ = fs::remove_file(&script_path);
            },
            "kwin-action-cleanup",
        )
        .detach();
}

async fn handle_command(
    conn: &Connection,
    state: &Arc<BridgeState>,
    obs: &obs::ObsHandle,
    raw_line: &[u8],
) {
    let text = String::from_utf8_lossy(raw_line);
    let trimmed = text.trim();
    if trimmed.is_empty() {
        return;
    }
    let Ok(cmd) = serde_json::from_str::<Command>(trimmed) else {
        return;
    };
    let action = cmd.action.trim();
    match action {
        "quit" => state.request_shutdown(),
        "restart_watcher" => start_watcher(conn, state).await,
        "refresh_desktops" => {
            let _ = emit_desktops_snapshot(conn, state).await;
        }
        "obs_config" => {
            obs.update_config(obs::ObsConfig {
                host: cmd.host.unwrap_or_else(|| "127.0.0.1".to_string()),
                port: cmd.port.unwrap_or(4455),
                password: cmd.password.unwrap_or_default(),
                enabled: cmd.enabled.unwrap_or(false),
            });
        }
        "obs_toggle_record" => obs.toggle_record(),
        "obs_toggle_pause" => obs.toggle_pause(),
        "obs_stop_record" => obs.stop_record(),
        "tiling_sync" => {
            if let Ok(mut tiling) = state.tiling.lock() {
                tiling.apply_sync(
                    cmd.enabled,
                    cmd.inner_gap,
                    cmd.outer_gap,
                    cmd.master_ratio,
                    cmd.excluded_classes,
                );
            }
            reload_tiling_script(conn, state).await;
        }
        "tiling_retile" => {
            let enabled = state.tiling.lock().map(|t| t.enabled).unwrap_or(false);
            if enabled {
                reload_tiling_script(conn, state).await;
            }
        }
        "tiling_toggle_float_active" => {
            let enabled = state.tiling.lock().map(|t| t.enabled).unwrap_or(false);
            if enabled {
                run_action_js(conn, state, tiling::build_toggle_float_active_js()).await;
            }
        }
        "tiling_swap_master" => {
            let swap_js = state
                .tiling
                .lock()
                .ok()
                .filter(|t| t.enabled)
                .map(|t| t.build_swap_master_js());
            if let Some(js) = swap_js {
                run_action_js(conn, state, js).await;
            }
        }
        _ => {
            let win_id = value_id_to_string(cmd.id.as_ref());
            if let Some(js) = build_action_js(action, &win_id) {
                run_action_js(conn, state, js).await;
            }
        }
    }
}

async fn stdin_loop(conn: Connection, state: Arc<BridgeState>, obs: obs::ObsHandle) {
    let Ok(stdin) = Async::new(StdinFd) else {
        // Si stdin no soporta epoll (ej. archivo regular), leer hasta EOF de forma directa.
        let mut buf = Vec::new();
        if io::stdin().read_to_end(&mut buf).is_ok() {
            for line in buf.split(|&b| b == b'\n') {
                if !line.is_empty() {
                    handle_command(&conn, &state, &obs, line).await;
                    if state.closing.load(Ordering::Acquire) {
                        break;
                    }
                }
            }
        }
        return;
    };

    let mut chunk = [0u8; 4096];
    let mut pending = Vec::new();

    loop {
        match stdin.read_with(|_| read_raw_fd(libc::STDIN_FILENO, &mut chunk)).await {
            Ok(0) => break,
            Ok(n) => {
                pending.extend_from_slice(&chunk[..n]);
                while let Some(pos) = pending.iter().position(|&b| b == b'\n') {
                    let line: Vec<u8> = pending.drain(..=pos).collect();
                    handle_command(&conn, &state, &obs, &line[..pos]).await;
                    if state.closing.load(Ordering::Acquire) {
                        return;
                    }
                }
            }
            Err(err) if err.kind() == io::ErrorKind::Interrupted => continue,
            Err(_) => break,
        }
    }
}

async fn wait_signal(read_fd: OwnedFd) {
    let Ok(async_fd) = Async::new(read_fd) else {
        return;
    };
    let mut buf = [0u8; 16];
    let _ = async_fd
        .read_with(|fd| read_raw_fd(fd.as_raw_fd(), &mut buf))
        .await;
}

async fn wait_name_lost(conn: Connection, state: Arc<BridgeState>) {
    let Ok(dbus_proxy) = DBusProxy::new(&conn).await else {
        return future::pending::<()>().await;
    };
    let Ok(mut stream) = dbus_proxy.receive_name_lost().await else {
        return future::pending::<()>().await;
    };
    while let Some(signal) = stream.next().await {
        if let Ok(args) = signal.args()
            && args.name.as_str() == DBUS_NAME
        {
            if !state.closing.load(Ordering::Acquire) {
                state.emit_status(false);
            }
            return;
        }
    }
}

async fn shutdown(conn: &Connection, state: &BridgeState) {
    if state.closing.swap(true, Ordering::SeqCst) {
        return;
    }

    unload_script(conn, WATCHER_SCRIPT_NAME).await;
    unload_script(conn, tiling::TILING_SCRIPT_NAME).await;
    tiling::remove_script_file(&state.tiling_path);

    let remaining: Vec<String> = state
        .pending_scripts
        .lock()
        .map(|mut set| set.drain().collect())
        .unwrap_or_default();
    for script_name in remaining {
        unload_script(conn, &script_name).await;
    }

    if let Ok(name) = WellKnownName::try_from(DBUS_NAME) {
        let _ = with_timeout(conn.release_name(name)).await;
    }
    let _ = conn.object_server().remove::<WindowsInterface, _>(DBUS_PATH).await;
}

async fn telemetry_loop(state: Arc<BridgeState>) {
    let mut collector = telemetry::TelemetryCollector::new();
    Timer::after(TELEMETRY_INITIAL_DELAY).await;
    loop {
        if state.closing.load(Ordering::Acquire) {
            return;
        }
        state.emit(&collector.collect_json());
        Timer::after(TELEMETRY_INTERVAL).await;
    }
}

async fn run() -> ExitCode {
    let sig_read_fd = match setup_signals() {
        Ok(fd) => fd,
        Err(_) => return ExitCode::FAILURE,
    };

    let tmpdir = match TempDir::new("mi-shell-kde-kwin-") {
        Ok(dir) => dir,
        Err(_) => return ExitCode::FAILURE,
    };
    let state = Arc::new(BridgeState::new(tmpdir));

    let iface = WindowsInterface {
        state: Arc::clone(&state),
    };
    let conn = match connection::Builder::session()
        .and_then(|b| b.serve_at(DBUS_PATH, iface))
    {
        Ok(builder) => match builder.build().await {
            Ok(conn) => conn,
            Err(_) => {
                state.emit_status(false);
                return ExitCode::FAILURE;
            }
        },
        Err(_) => {
            state.emit_status(false);
            return ExitCode::FAILURE;
        }
    };

    let name_flags = RequestNameFlags::AllowReplacement | RequestNameFlags::ReplaceExisting;
    let well_known = match WellKnownName::try_from(DBUS_NAME) {
        Ok(name) => name,
        Err(_) => {
            state.emit_status(false);
            return ExitCode::FAILURE;
        }
    };
    if conn.request_name_with_flags(well_known, name_flags).await.is_err() {
        state.emit_status(false);
        return ExitCode::FAILURE;
    }

    let obs_handle = match obs::ObsHandle::new() {
        Ok(h) => h,
        Err(_) => return ExitCode::FAILURE,
    };

    start_watcher(&conn, &state).await;

    let desktops_conn = conn.clone();
    let desktops_state = Arc::clone(&state);
    conn.executor()
        .spawn(desktops_loop(desktops_conn, desktops_state), "kwin-desktops")
        .detach();

    let telemetry_state = Arc::clone(&state);
    conn.executor()
        .spawn(telemetry_loop(telemetry_state), "hardware-telemetry")
        .detach();

    let obs_task_handle = obs_handle.clone();
    let obs_state_check = Arc::clone(&state);
    let obs_state_emit = Arc::clone(&state);
    conn.executor()
        .spawn(
            obs::obs_loop(
                obs_task_handle,
                move || obs_state_check.closing.load(Ordering::Acquire),
                move |val| obs_state_emit.emit(val),
            ),
            "obs-websocket",
        )
        .detach();

    let stdin_task = stdin_loop(conn.clone(), Arc::clone(&state), obs_handle);
    let signal_task = wait_signal(sig_read_fd);
    let name_lost_task = wait_name_lost(conn.clone(), Arc::clone(&state));

    future::or(future::or(stdin_task, signal_task), name_lost_task).await;

    shutdown(&conn, &state).await;
    drop(conn);
    ExitCode::SUCCESS
}

fn main() -> ExitCode {
    zbus::block_on(run())
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn activate_script_switches_desktop_unminimizes_and_focuses() {
        let js = build_action_js("activate", "{abc-123}").expect("script de activate");
        let idx_desktop = js
            .find("workspace.currentDesktop = w.desktops[0];")
            .expect("debe cambiar de escritorio virtual");
        let idx_unmin = js
            .find("w.minimized = false;")
            .expect("debe desminimizar la ventana");
        let idx_focus = js
            .find("workspace.activeWindow = w;")
            .expect("debe enfocar la ventana");

        assert!(js.contains("const targetId = \"{abc-123}\";"));
        assert!(js.contains("if (w.desktops[j] === cur)"));
        assert!(idx_desktop < idx_unmin);
        assert!(idx_unmin < idx_focus);
    }

    #[test]
    fn activate_script_escapes_special_chars_in_id() {
        let js = build_action_js("activate", "win\"\\id").expect("script de activate");
        assert!(js.contains("const targetId = \"win\\\"\\\\id\";"));
    }
}
