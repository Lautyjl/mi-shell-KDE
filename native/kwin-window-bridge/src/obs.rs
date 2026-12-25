//! Cliente liviano de OBS WebSocket v5 sin dependencias externas ni TLS.
//!
//! Implementa el handshake RFC 6455, framing WebSocket mínimo (text/ping/pong/close/continuation),
//! SHA-1 (RFC 3174), SHA-256 (FIPS 180-4), Base64 (RFC 4648) y el flujo oficial de
//! `obs-websocket` v5 (`Hello` op 0 → `Identify` op 1 → `Identified` op 2, `GetRecordStatus`
//! y eventos `RecordStateChanged`).
//!
//! Cuando OBS está cerrado, reintenta silenciosamente cada 6 segundos sin emitir spam ni
//! consumir CPU.

use std::collections::VecDeque;
use std::io;
use std::net::{TcpStream, ToSocketAddrs};
use std::os::fd::{AsRawFd, FromRawFd, OwnedFd};
use std::sync::{Arc, Mutex};
use std::time::Duration;

use async_io::{Async, Timer};
use futures_lite::future;
use serde_json::{Value, json};

const WS_GUID: &str = "258EAFA5-E914-47DA-95CA-C5AB0DC85B11";
const MAX_WS_PAYLOAD: usize = 1024 * 1024; // 1 MiB
const MAX_HTTP_HEADER: usize = 16 * 1024; // 16 KiB
const RECONNECT_DELAY: Duration = Duration::from_secs(6);
const AUTH_RETRY_DELAY: Duration = Duration::from_secs(30);
const IO_TIMEOUT: Duration = Duration::from_secs(5);
const EVENT_SUB_OUTPUTS: u32 = 1 << 6; // 64 — incluye RecordStateChanged

const OP_HELLO: u64 = 0;
const OP_IDENTIFY: u64 = 1;
const OP_IDENTIFIED: u64 = 2;
const OP_EVENT: u64 = 5;
const OP_REQUEST: u64 = 6;
const OP_REQUEST_RESPONSE: u64 = 7;

const CLOSE_AUTH_FAILED: u16 = 4009;

#[derive(Clone, Debug, PartialEq, Eq)]
pub struct ObsConfig {
    pub host: String,
    pub port: u16,
    pub password: String,
    pub enabled: bool,
}

impl Default for ObsConfig {
    fn default() -> Self {
        Self {
            host: "127.0.0.1".to_string(),
            port: 4455,
            password: String::new(),
            enabled: false,
        }
    }
}

#[derive(Clone, Debug, PartialEq, Eq)]
pub struct ObsStateSnapshot {
    pub connected: bool,
    pub recording: bool,
    pub paused: bool,
    pub record_time_ms: u64,
    pub error: String,
}

impl Default for ObsStateSnapshot {
    fn default() -> Self {
        Self {
            connected: false,
            recording: false,
            paused: false,
            record_time_ms: 0,
            error: String::new(),
        }
    }
}

impl ObsStateSnapshot {
    pub fn to_json(&self) -> Value {
        json!({
            "type": "obs",
            "connected": self.connected,
            "recording": self.recording,
            "paused": self.paused,
            "recordTimeMs": self.record_time_ms,
            "error": self.error,
        })
    }
}

#[derive(Clone, Debug)]
enum ObsCommand {
    Reconfigure,
    ToggleRecord,
    TogglePause,
    StopRecord,
}

struct ObsShared {
    config: Mutex<ObsConfig>,
    queue: Mutex<VecDeque<ObsCommand>>,
    event_fd: OwnedFd,
}

#[derive(Clone)]
pub struct ObsHandle {
    shared: Arc<ObsShared>,
}

impl ObsHandle {
    pub fn new() -> io::Result<Self> {
        let raw_fd = unsafe { libc::eventfd(0, libc::EFD_NONBLOCK | libc::EFD_CLOEXEC) };
        if raw_fd < 0 {
            return Err(io::Error::last_os_error());
        }
        let event_fd = unsafe { OwnedFd::from_raw_fd(raw_fd) };
        Ok(Self {
            shared: Arc::new(ObsShared {
                config: Mutex::new(ObsConfig::default()),
                queue: Mutex::new(VecDeque::new()),
                event_fd,
            }),
        })
    }

    fn wake(&self) {
        let val: u64 = 1;
        unsafe {
            let _ = libc::write(
                self.shared.event_fd.as_raw_fd(),
                (&val as *const u64).cast(),
                std::mem::size_of::<u64>(),
            );
        }
    }

    fn push_cmd(&self, cmd: ObsCommand) {
        if let Ok(mut q) = self.shared.queue.lock() {
            q.push_back(cmd);
        }
        self.wake();
    }

    pub fn update_config(&self, cfg: ObsConfig) {
        let sanitized = ObsConfig {
            host: {
                let trimmed = cfg.host.trim();
                if trimmed.is_empty() {
                    "127.0.0.1".to_string()
                } else {
                    trimmed.to_string()
                }
            },
            port: if cfg.port == 0 { 4455 } else { cfg.port },
            password: cfg.password,
            enabled: cfg.enabled,
        };
        if let Ok(mut cur) = self.shared.config.lock() {
            *cur = sanitized;
        }
        self.push_cmd(ObsCommand::Reconfigure);
    }

    pub fn toggle_record(&self) {
        self.push_cmd(ObsCommand::ToggleRecord);
    }

    pub fn toggle_pause(&self) {
        self.push_cmd(ObsCommand::TogglePause);
    }

    pub fn stop_record(&self) {
        self.push_cmd(ObsCommand::StopRecord);
    }

    fn current_config(&self) -> ObsConfig {
        self.shared
            .config
            .lock()
            .map(|c| c.clone())
            .unwrap_or_default()
    }

    fn drain_commands(&self) -> Vec<ObsCommand> {
        let mut out = Vec::new();
        if let Ok(mut q) = self.shared.queue.lock() {
            out.extend(q.drain(..));
        }
        out
    }

    fn dup_event_fd(&self) -> io::Result<OwnedFd> {
        let raw = unsafe { libc::fcntl(self.shared.event_fd.as_raw_fd(), libc::F_DUPFD_CLOEXEC, 0) };
        if raw < 0 {
            return Err(io::Error::last_os_error());
        }
        Ok(unsafe { OwnedFd::from_raw_fd(raw) })
    }
}

async fn wait_event_fd(async_fd: &Async<OwnedFd>) {
    let mut buf = [0u8; 8];
    let _ = async_fd
        .read_with(|fd| {
            let n = unsafe { libc::read(fd.as_raw_fd(), buf.as_mut_ptr().cast(), buf.len()) };
            if n < 0 {
                Err(io::Error::last_os_error())
            } else {
                Ok(n as usize)
            }
        })
        .await;
}

async fn sleep_or_wake(duration: Duration, event_fd: &Async<OwnedFd>) -> bool {
    enum Pick {
        Timer,
        Woke,
    }
    let t = async {
        Timer::after(duration).await;
        Pick::Timer
    };
    let w = async {
        wait_event_fd(event_fd).await;
        Pick::Woke
    };
    matches!(future::or(t, w).await, Pick::Woke)
}

async fn with_timeout<T, F>(duration: Duration, fut: F) -> io::Result<T>
where
    F: std::future::Future<Output = io::Result<T>>,
{
    let work = async { fut.await };
    let timeout = async {
        Timer::after(duration).await;
        Err(io::Error::new(io::ErrorKind::TimedOut, "timeout"))
    };
    future::or(work, timeout).await
}

struct WsConn {
    stream: Async<TcpStream>,
    read_buf: Vec<u8>,
}

enum WsFrame {
    Text(String),
    Close(Option<u16>),
    Ping(Vec<u8>),
    Pong,
}

impl WsConn {
    async fn connect(host: &str, port: u16) -> io::Result<Self> {
        let addr_str = format!("{host}:{port}");
        let mut addrs = addr_str.to_socket_addrs()?;
        let addr = addrs
            .next()
            .ok_or_else(|| io::Error::new(io::ErrorKind::InvalidInput, "host inválido"))?;
        let stream = with_timeout(IO_TIMEOUT, Async::<TcpStream>::connect(addr)).await?;
        let _ = stream.get_ref().set_nodelay(true);

        let mut ws = Self {
            stream,
            read_buf: Vec::with_capacity(2048),
        };
        ws.handshake(host, port).await?;
        Ok(ws)
    }

    async fn read_more(&mut self) -> io::Result<usize> {
        let mut tmp = [0u8; 4096];
        let n = self
            .stream
            .read_with(|s| io::Read::read(&mut &*s, &mut tmp))
            .await?;
        if n > 0 {
            self.read_buf.extend_from_slice(&tmp[..n]);
        }
        Ok(n)
    }

    async fn read_exact_bytes(&mut self, count: usize) -> io::Result<Vec<u8>> {
        while self.read_buf.len() < count {
            let n = self.read_more().await?;
            if n == 0 {
                return Err(io::Error::new(
                    io::ErrorKind::UnexpectedEof,
                    "conexión cerrada por OBS",
                ));
            }
        }
        Ok(self.read_buf.drain(..count).collect())
    }

    async fn write_all(&self, data: &[u8]) -> io::Result<()> {
        let mut sent = 0;
        while sent < data.len() {
            let n = self
                .stream
                .write_with(|s| io::Write::write(&mut &*s, &data[sent..]))
                .await?;
            if n == 0 {
                return Err(io::Error::new(
                    io::ErrorKind::WriteZero,
                    "escritura vacía en socket OBS",
                ));
            }
            sent += n;
        }
        Ok(())
    }

    async fn handshake(&mut self, host: &str, port: u16) -> io::Result<()> {
        let mut key_bytes = [0u8; 16];
        fill_random(&mut key_bytes);
        let ws_key = base64_encode(&key_bytes);

        let req = format!(
            "GET / HTTP/1.1\r\n\
             Host: {host}:{port}\r\n\
             Upgrade: websocket\r\n\
             Connection: Upgrade\r\n\
             Sec-WebSocket-Key: {ws_key}\r\n\
             Sec-WebSocket-Version: 13\r\n\
             \r\n"
        );
        with_timeout(IO_TIMEOUT, self.write_all(req.as_bytes())).await?;

        let header_end = with_timeout(IO_TIMEOUT, async {
            loop {
                if let Some(pos) = find_subslice(&self.read_buf, b"\r\n\r\n") {
                    return Ok(pos + 4);
                }
                if self.read_buf.len() > MAX_HTTP_HEADER {
                    return Err(io::Error::new(
                        io::ErrorKind::InvalidData,
                        "cabecera HTTP excesiva",
                    ));
                }
                let n = self.read_more().await?;
                if n == 0 {
                    return Err(io::Error::new(
                        io::ErrorKind::UnexpectedEof,
                        "EOF en handshake WebSocket",
                    ));
                }
            }
        })
        .await?;

        let header_bytes: Vec<u8> = self.read_buf.drain(..header_end).collect();
        let header_text = String::from_utf8_lossy(&header_bytes);
        let mut lines = header_text.split("\r\n");
        let status_line = lines.next().unwrap_or("");
        if !status_line.contains(" 101") {
            return Err(io::Error::new(
                io::ErrorKind::InvalidData,
                "respuesta no es HTTP 101",
            ));
        }

        let expected_accept = compute_ws_accept(&ws_key);
        let mut accept_ok = false;
        for line in lines {
            if let Some((name, val)) = line.split_once(':')
                && name.trim().eq_ignore_ascii_case("sec-websocket-accept")
                && val.trim() == expected_accept
            {
                accept_ok = true;
                break;
            }
        }
        if !accept_ok {
            return Err(io::Error::new(
                io::ErrorKind::InvalidData,
                "Sec-WebSocket-Accept inválido",
            ));
        }

        Ok(())
    }

    async fn send_frame(&self, opcode: u8, payload: &[u8]) -> io::Result<()> {
        let frame = encode_client_frame(opcode, payload);
        self.write_all(&frame).await
    }

    async fn send_text(&self, text: &str) -> io::Result<()> {
        self.send_frame(0x1, text.as_bytes()).await
    }

    async fn send_json(&self, value: &Value) -> io::Result<()> {
        let text = serde_json::to_string(value)
            .map_err(|_| io::Error::new(io::ErrorKind::InvalidData, "json inválido"))?;
        self.send_text(&text).await
    }

    async fn read_frame(&mut self) -> io::Result<WsFrame> {
        let mut frag_buf: Option<Vec<u8>> = None;

        loop {
            let hdr = self.read_exact_bytes(2).await?;
            let fin = (hdr[0] & 0x80) != 0;
            let opcode = hdr[0] & 0x0F;
            let masked = (hdr[1] & 0x80) != 0;
            let mut len = (hdr[1] & 0x7F) as usize;

            if len == 126 {
                let ext = self.read_exact_bytes(2).await?;
                len = u16::from_be_bytes([ext[0], ext[1]]) as usize;
            } else if len == 127 {
                let ext = self.read_exact_bytes(8).await?;
                let raw_len = u64::from_be_bytes([
                    ext[0], ext[1], ext[2], ext[3], ext[4], ext[5], ext[6], ext[7],
                ]);
                if raw_len > MAX_WS_PAYLOAD as u64 {
                    return Err(io::Error::new(
                        io::ErrorKind::InvalidData,
                        "frame WS demasiado grande",
                    ));
                }
                len = raw_len as usize;
            }

            if len > MAX_WS_PAYLOAD {
                return Err(io::Error::new(
                    io::ErrorKind::InvalidData,
                    "payload WS excede el límite",
                ));
            }

            let mask_key = if masked {
                let m = self.read_exact_bytes(4).await?;
                Some([m[0], m[1], m[2], m[3]])
            } else {
                None
            };

            let mut payload = if len > 0 {
                self.read_exact_bytes(len).await?
            } else {
                Vec::new()
            };

            if let Some(mask) = mask_key {
                for (i, b) in payload.iter_mut().enumerate() {
                    *b ^= mask[i & 3];
                }
            }

            match opcode {
                0x8 => {
                    let code = if payload.len() >= 2 {
                        Some(u16::from_be_bytes([payload[0], payload[1]]))
                    } else {
                        None
                    };
                    return Ok(WsFrame::Close(code));
                }
                0x9 => return Ok(WsFrame::Ping(payload)),
                0xA => return Ok(WsFrame::Pong),
                0x1 => {
                    if fin {
                        let text = String::from_utf8(payload).map_err(|_| {
                            io::Error::new(io::ErrorKind::InvalidData, "texto WS no UTF-8")
                        })?;
                        return Ok(WsFrame::Text(text));
                    }
                    frag_buf = Some(payload);
                }
                0x0 => {
                    if let Some(ref mut buf) = frag_buf {
                        if buf.len().saturating_add(payload.len()) > MAX_WS_PAYLOAD {
                            return Err(io::Error::new(
                                io::ErrorKind::InvalidData,
                                "mensaje fragmentado excede el límite",
                            ));
                        }
                        buf.extend_from_slice(&payload);
                        if fin {
                            let full = frag_buf.take().unwrap_or_default();
                            let text = String::from_utf8(full).map_err(|_| {
                                io::Error::new(io::ErrorKind::InvalidData, "texto WS no UTF-8")
                            })?;
                            return Ok(WsFrame::Text(text));
                        }
                    }
                }
                _ => {
                    // Ignora frames binarios o desconocidos
                }
            }
        }
    }
}

fn encode_client_frame(opcode: u8, payload: &[u8]) -> Vec<u8> {
    let mut mask = [0u8; 4];
    fill_random(&mut mask);
    encode_client_frame_with_mask(opcode, payload, mask)
}

fn encode_client_frame_with_mask(opcode: u8, payload: &[u8], mask: [u8; 4]) -> Vec<u8> {
    let len = payload.len();
    let mut frame = Vec::with_capacity(len + 14);
    frame.push(0x80 | (opcode & 0x0F));
    if len <= 125 {
        frame.push(0x80 | (len as u8));
    } else if len <= 65535 {
        frame.push(0x80 | 126);
        frame.extend_from_slice(&(len as u16).to_be_bytes());
    } else {
        frame.push(0x80 | 127);
        frame.extend_from_slice(&(len as u64).to_be_bytes());
    }
    frame.extend_from_slice(&mask);
    for (i, &b) in payload.iter().enumerate() {
        frame.push(b ^ mask[i & 3]);
    }
    frame
}

fn find_subslice(haystack: &[u8], needle: &[u8]) -> Option<usize> {
    haystack.windows(needle.len()).position(|w| w == needle)
}

fn fill_random(dest: &mut [u8]) {
    let n = unsafe { libc::getrandom(dest.as_mut_ptr().cast(), dest.len(), 0) };
    if n == dest.len() as isize {
        return;
    }
    // Respaldo determinista mínimo si getrandom no estuviera disponible
    let pid = std::process::id() as u64;
    let nanos = std::time::SystemTime::now()
        .duration_since(std::time::UNIX_EPOCH)
        .map(|d| d.as_nanos() as u64)
        .unwrap_or(0x9E37_79B9_7F4A_7C15);
    let mut s = pid ^ nanos ^ 0xA5A5_5A5A_1234_5678;
    for b in dest.iter_mut() {
        s ^= s << 13;
        s ^= s >> 7;
        s ^= s << 17;
        *b = (s & 0xFF) as u8;
    }
}

pub fn compute_ws_accept(key: &str) -> String {
    let mut input = Vec::with_capacity(key.len() + WS_GUID.len());
    input.extend_from_slice(key.as_bytes());
    input.extend_from_slice(WS_GUID.as_bytes());
    base64_encode(&sha1(&input))
}

pub fn compute_obs_auth(password: &str, salt: &str, challenge: &str) -> String {
    let mut secret_in = Vec::with_capacity(password.len() + salt.len());
    secret_in.extend_from_slice(password.as_bytes());
    secret_in.extend_from_slice(salt.as_bytes());
    let secret = base64_encode(&sha256(&secret_in));

    let mut auth_in = Vec::with_capacity(secret.len() + challenge.len());
    auth_in.extend_from_slice(secret.as_bytes());
    auth_in.extend_from_slice(challenge.as_bytes());
    base64_encode(&sha256(&auth_in))
}

fn build_identify(rpc_version: u64, auth: Option<String>) -> Value {
    let mut d = json!({
        "rpcVersion": rpc_version,
        "eventSubscriptions": EVENT_SUB_OUTPUTS,
    });
    if let Some(auth_val) = auth
        && let Some(obj) = d.as_object_mut()
    {
        obj.insert("authentication".to_string(), Value::String(auth_val));
    }
    json!({
        "op": OP_IDENTIFY,
        "d": d,
    })
}

fn build_request(request_type: &str, request_id: &str) -> Value {
    json!({
        "op": OP_REQUEST,
        "d": {
            "requestType": request_type,
            "requestId": request_id,
        }
    })
}

fn emit_if_changed<F>(last: &mut Option<ObsStateSnapshot>, next: &ObsStateSnapshot, emit: &F)
where
    F: Fn(&Value),
{
    if last.as_ref() != Some(next) {
        *last = Some(next.clone());
        emit(&next.to_json());
    }
}

pub async fn obs_loop<F, S>(handle: ObsHandle, is_closing: S, emit: F)
where
    F: Fn(&Value),
    S: Fn() -> bool,
{
    let Ok(dup_fd) = handle.dup_event_fd() else {
        return;
    };
    let Ok(event_async) = Async::new(dup_fd) else {
        return;
    };

    let mut last_emitted: Option<ObsStateSnapshot> = None;
    let mut req_seq: u64 = 0;

    loop {
        if is_closing() {
            return;
        }

        // Drena comandos pendientes cuando no hay conexión activa
        let _ = handle.drain_commands();
        let cfg = handle.current_config();

        if !cfg.enabled {
            let off = ObsStateSnapshot::default();
            emit_if_changed(&mut last_emitted, &off, &emit);
            wait_event_fd(&event_async).await;
            continue;
        }

        let mut ws = match WsConn::connect(&cfg.host, cfg.port).await {
            Ok(conn) => conn,
            Err(_) => {
                let down = ObsStateSnapshot::default();
                emit_if_changed(&mut last_emitted, &down, &emit);
                let _ = sleep_or_wake(RECONNECT_DELAY, &event_async).await;
                continue;
            }
        };

        let mut state = ObsStateSnapshot::default();
        let mut auth_failed = false;
        let mut reconfigured = false;

        enum SessionEvent {
            Frame(io::Result<WsFrame>),
            Wake,
        }

        loop {
            if is_closing() {
                let _ = ws.send_frame(0x8, &[]).await;
                return;
            }

            let ev = {
                let f = async { SessionEvent::Frame(ws.read_frame().await) };
                let w = async {
                    wait_event_fd(&event_async).await;
                    SessionEvent::Wake
                };
                future::or(f, w).await
            };

            match ev {
                SessionEvent::Wake => {
                    for cmd in handle.drain_commands() {
                        match cmd {
                            ObsCommand::Reconfigure => {
                                let new_cfg = handle.current_config();
                                if new_cfg != cfg {
                                    reconfigured = true;
                                    break;
                                }
                            }
                            ObsCommand::ToggleRecord => {
                                if state.connected {
                                    req_seq += 1;
                                    let _ = ws
                                        .send_json(&build_request(
                                            "ToggleRecord",
                                            &format!("tr-{req_seq}"),
                                        ))
                                        .await;
                                }
                            }
                            ObsCommand::TogglePause => {
                                if state.connected {
                                    req_seq += 1;
                                    let _ = ws
                                        .send_json(&build_request(
                                            "ToggleRecordPause",
                                            &format!("tp-{req_seq}"),
                                        ))
                                        .await;
                                }
                            }
                            ObsCommand::StopRecord => {
                                if state.connected {
                                    req_seq += 1;
                                    let _ = ws
                                        .send_json(&build_request(
                                            "StopRecord",
                                            &format!("sr-{req_seq}"),
                                        ))
                                        .await;
                                }
                            }
                        }
                    }
                    if reconfigured {
                        let _ = ws.send_frame(0x8, &[]).await;
                        break;
                    }
                }
                SessionEvent::Frame(Err(_)) => break,
                SessionEvent::Frame(Ok(WsFrame::Ping(data))) => {
                    if ws.send_frame(0xA, &data).await.is_err() {
                        break;
                    }
                }
                SessionEvent::Frame(Ok(WsFrame::Pong)) => {}
                SessionEvent::Frame(Ok(WsFrame::Close(code))) => {
                    if code == Some(CLOSE_AUTH_FAILED) {
                        auth_failed = true;
                    }
                    break;
                }
                SessionEvent::Frame(Ok(WsFrame::Text(text))) => {
                    let Ok(msg) = serde_json::from_str::<Value>(&text) else {
                        continue;
                    };
                    let op = msg.get("op").and_then(Value::as_u64).unwrap_or(999);
                    let d = msg.get("d").unwrap_or(&Value::Null);

                    match op {
                        OP_HELLO => {
                            let rpc_version =
                                d.get("rpcVersion").and_then(Value::as_u64).unwrap_or(1);
                            let auth = if let Some(auth_obj) = d.get("authentication") {
                                let challenge = auth_obj
                                    .get("challenge")
                                    .and_then(Value::as_str)
                                    .unwrap_or("");
                                let salt = auth_obj
                                    .get("salt")
                                    .and_then(Value::as_str)
                                    .unwrap_or("");
                                if cfg.password.is_empty() {
                                    auth_failed = true;
                                    let _ = ws.send_frame(0x8, &[]).await;
                                    break;
                                }
                                Some(compute_obs_auth(&cfg.password, salt, challenge))
                            } else {
                                None
                            };
                            if ws.send_json(&build_identify(rpc_version, auth)).await.is_err() {
                                break;
                            }
                        }
                        OP_IDENTIFIED => {
                            state.connected = true;
                            state.error.clear();
                            emit_if_changed(&mut last_emitted, &state, &emit);
                            req_seq += 1;
                            if ws
                                .send_json(&build_request(
                                    "GetRecordStatus",
                                    &format!("rs-{req_seq}"),
                                ))
                                .await
                                .is_err()
                            {
                                break;
                            }
                        }
                        OP_REQUEST_RESPONSE => {
                            let req_type = d
                                .get("requestType")
                                .and_then(Value::as_str)
                                .unwrap_or("");
                            let ok = d
                                .get("requestStatus")
                                .and_then(|s| s.get("result"))
                                .and_then(Value::as_bool)
                                .unwrap_or(false);
                            if req_type == "GetRecordStatus" && ok {
                                if let Some(rd) = d.get("responseData") {
                                    state.recording = rd
                                        .get("outputActive")
                                        .and_then(Value::as_bool)
                                        .unwrap_or(false);
                                    state.paused = rd
                                        .get("outputPaused")
                                        .and_then(Value::as_bool)
                                        .unwrap_or(false);
                                    state.record_time_ms = rd
                                        .get("outputDuration")
                                        .and_then(Value::as_u64)
                                        .unwrap_or(0);
                                    emit_if_changed(&mut last_emitted, &state, &emit);
                                }
                            }
                        }
                        OP_EVENT => {
                            let ev_type = d
                                .get("eventType")
                                .and_then(Value::as_str)
                                .unwrap_or("");
                            if ev_type == "RecordStateChanged" {
                                if let Some(ed) = d.get("eventData") {
                                    let output_state = ed
                                        .get("outputState")
                                        .and_then(Value::as_str)
                                        .unwrap_or("");
                                    let active = ed
                                        .get("outputActive")
                                        .and_then(Value::as_bool)
                                        .unwrap_or(state.recording);

                                    match output_state {
                                        "OBS_WEBSOCKET_OUTPUT_PAUSED" => {
                                            state.recording = true;
                                            state.paused = true;
                                        }
                                        "OBS_WEBSOCKET_OUTPUT_RESUMED" => {
                                            state.recording = true;
                                            state.paused = false;
                                        }
                                        "OBS_WEBSOCKET_OUTPUT_STARTED" => {
                                            state.recording = true;
                                            state.paused = false;
                                            state.record_time_ms = 0;
                                        }
                                        "OBS_WEBSOCKET_OUTPUT_STOPPED" => {
                                            state.recording = false;
                                            state.paused = false;
                                            state.record_time_ms = 0;
                                        }
                                        _ => {
                                            state.recording = active;
                                            if !active {
                                                state.paused = false;
                                                state.record_time_ms = 0;
                                            }
                                        }
                                    }
                                    emit_if_changed(&mut last_emitted, &state, &emit);
                                    // Sincroniza outputDuration real desde OBS
                                    req_seq += 1;
                                    let _ = ws
                                        .send_json(&build_request(
                                            "GetRecordStatus",
                                            &format!("rs-{req_seq}"),
                                        ))
                                        .await;
                                }
                            }
                        }
                        _ => {}
                    }
                }
            }
        }

        if is_closing() {
            return;
        }

        if auth_failed {
            let err_state = ObsStateSnapshot {
                connected: false,
                recording: false,
                paused: false,
                record_time_ms: 0,
                error: "auth".to_string(),
            };
            emit_if_changed(&mut last_emitted, &err_state, &emit);
            let _ = sleep_or_wake(AUTH_RETRY_DELAY, &event_async).await;
            continue;
        }

        if !reconfigured {
            let down = ObsStateSnapshot::default();
            emit_if_changed(&mut last_emitted, &down, &emit);
            let _ = sleep_or_wake(RECONNECT_DELAY, &event_async).await;
        }
    }
}

// =============================================================================
// Cripto mínima en Rust puro (sin crates pesados): Base64, SHA-1, SHA-256
// =============================================================================

pub fn base64_encode(input: &[u8]) -> String {
    const TABLE: &[u8; 64] = b"ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
    let mut out = String::with_capacity(input.len().div_ceil(3) * 4);
    for chunk in input.chunks(3) {
        let b0 = chunk[0] as u32;
        let b1 = if chunk.len() > 1 { chunk[1] as u32 } else { 0 };
        let b2 = if chunk.len() > 2 { chunk[2] as u32 } else { 0 };
        let n = (b0 << 16) | (b1 << 8) | b2;

        out.push(TABLE[((n >> 18) & 0x3F) as usize] as char);
        out.push(TABLE[((n >> 12) & 0x3F) as usize] as char);
        if chunk.len() > 1 {
            out.push(TABLE[((n >> 6) & 0x3F) as usize] as char);
        } else {
            out.push('=');
        }
        if chunk.len() > 2 {
            out.push(TABLE[(n & 0x3F) as usize] as char);
        } else {
            out.push('=');
        }
    }
    out
}

pub fn sha1(data: &[u8]) -> [u8; 20] {
    let mut h0: u32 = 0x6745_2301;
    let mut h1: u32 = 0xEFCD_AB89;
    let mut h2: u32 = 0x98BA_DCFE;
    let mut h3: u32 = 0x1032_5476;
    let mut h4: u32 = 0xC3D2_E1F0;

    let bit_len = (data.len() as u64) * 8;
    let mut msg = data.to_vec();
    msg.push(0x80);
    while (msg.len() % 64) != 56 {
        msg.push(0);
    }
    msg.extend_from_slice(&bit_len.to_be_bytes());

    let mut w = [0u32; 80];
    for chunk in msg.chunks_exact(64) {
        for i in 0..16 {
            w[i] = u32::from_be_bytes([
                chunk[i * 4],
                chunk[i * 4 + 1],
                chunk[i * 4 + 2],
                chunk[i * 4 + 3],
            ]);
        }
        for i in 16..80 {
            w[i] = (w[i - 3] ^ w[i - 8] ^ w[i - 14] ^ w[i - 16]).rotate_left(1);
        }

        let (mut a, mut b, mut c, mut d, mut e) = (h0, h1, h2, h3, h4);
        for (i, &wi) in w.iter().enumerate() {
            let (f, k) = match i {
                0..=19 => ((b & c) | ((!b) & d), 0x5A82_7999),
                20..=39 => (b ^ c ^ d, 0x6ED9_EBA1),
                40..=59 => ((b & c) | (b & d) | (c & d), 0x8F1B_BCDC),
                _ => (b ^ c ^ d, 0xCA62_C1D6),
            };
            let temp = a
                .rotate_left(5)
                .wrapping_add(f)
                .wrapping_add(e)
                .wrapping_add(k)
                .wrapping_add(wi);
            e = d;
            d = c;
            c = b.rotate_left(30);
            b = a;
            a = temp;
        }

        h0 = h0.wrapping_add(a);
        h1 = h1.wrapping_add(b);
        h2 = h2.wrapping_add(c);
        h3 = h3.wrapping_add(d);
        h4 = h4.wrapping_add(e);
    }

    let mut out = [0u8; 20];
    out[0..4].copy_from_slice(&h0.to_be_bytes());
    out[4..8].copy_from_slice(&h1.to_be_bytes());
    out[8..12].copy_from_slice(&h2.to_be_bytes());
    out[12..16].copy_from_slice(&h3.to_be_bytes());
    out[16..20].copy_from_slice(&h4.to_be_bytes());
    out
}

pub fn sha256(data: &[u8]) -> [u8; 32] {
    const K: [u32; 64] = [
        0x428a_2f98, 0x7137_4491, 0xb5c0_fbcf, 0xe9b5_dba5, 0x3956_c25b, 0x59f1_11f1, 0x923f_82a4,
        0xab1c_5ed5, 0xd807_aa98, 0x1283_5b01, 0x2431_85be, 0x550c_7dc3, 0x72be_5d74, 0x80de_b1fe,
        0x9bdc_06a7, 0xc19b_f174, 0xe49b_69c1, 0xefbe_4786, 0x0fc1_9dc6, 0x240c_a1cc, 0x2de9_2c6f,
        0x4a74_84aa, 0x5cb0_a9dc, 0x76f9_88da, 0x983e_5152, 0xa831_c66d, 0xb003_27c8, 0xbf59_7fc7,
        0xc6e0_0bf3, 0xd5a7_9147, 0x06ca_6351, 0x1429_2967, 0x27b7_0a85, 0x2e1b_2138, 0x4d2c_6dfc,
        0x5338_0d13, 0x650a_7354, 0x766a_0abb, 0x81c2_c92e, 0x9272_2c85, 0xa2bf_e8a1, 0xa81a_664b,
        0xc24b_8b70, 0xc76c_51a3, 0xd192_e819, 0xd699_0624, 0xf40e_3585, 0x106a_a070, 0x19a4_c116,
        0x1e37_6c08, 0x2748_774c, 0x34b0_bcb5, 0x391c_0cb3, 0x4ed8_aa4a, 0x5b9c_ca4f, 0x682e_6ff3,
        0x748f_82ee, 0x78a5_636f, 0x84c8_7814, 0x8cc7_0208, 0x90be_fffa, 0xa450_6ceb, 0xbef9_a3f7,
        0xc671_78f2,
    ];

    let mut h: [u32; 8] = [
        0x6a09_e667,
        0xbb67_ae85,
        0x3c6e_f372,
        0xa54f_f53a,
        0x510e_527f,
        0x9b05_688c,
        0x1f83_d9ab,
        0x5be0_cd19,
    ];

    let bit_len = (data.len() as u64) * 8;
    let mut msg = data.to_vec();
    msg.push(0x80);
    while (msg.len() % 64) != 56 {
        msg.push(0);
    }
    msg.extend_from_slice(&bit_len.to_be_bytes());

    let mut w = [0u32; 64];
    for chunk in msg.chunks_exact(64) {
        for i in 0..16 {
            w[i] = u32::from_be_bytes([
                chunk[i * 4],
                chunk[i * 4 + 1],
                chunk[i * 4 + 2],
                chunk[i * 4 + 3],
            ]);
        }
        for i in 16..64 {
            let s0 = w[i - 15].rotate_right(7) ^ w[i - 15].rotate_right(18) ^ (w[i - 15] >> 3);
            let s1 = w[i - 2].rotate_right(17) ^ w[i - 2].rotate_right(19) ^ (w[i - 2] >> 10);
            w[i] = w[i - 16]
                .wrapping_add(s0)
                .wrapping_add(w[i - 7])
                .wrapping_add(s1);
        }

        let [mut a, mut b, mut c, mut d, mut e, mut f, mut g, mut hh] = h;
        for i in 0..64 {
            let s1 = e.rotate_right(6) ^ e.rotate_right(11) ^ e.rotate_right(25);
            let ch = (e & f) ^ ((!e) & g);
            let temp1 = hh
                .wrapping_add(s1)
                .wrapping_add(ch)
                .wrapping_add(K[i])
                .wrapping_add(w[i]);
            let s0 = a.rotate_right(2) ^ a.rotate_right(13) ^ a.rotate_right(22);
            let maj = (a & b) ^ (a & c) ^ (b & c);
            let temp2 = s0.wrapping_add(maj);

            hh = g;
            g = f;
            f = e;
            e = d.wrapping_add(temp1);
            d = c;
            c = b;
            b = a;
            a = temp1.wrapping_add(temp2);
        }

        h[0] = h[0].wrapping_add(a);
        h[1] = h[1].wrapping_add(b);
        h[2] = h[2].wrapping_add(c);
        h[3] = h[3].wrapping_add(d);
        h[4] = h[4].wrapping_add(e);
        h[5] = h[5].wrapping_add(f);
        h[6] = h[6].wrapping_add(g);
        h[7] = h[7].wrapping_add(hh);
    }

    let mut out = [0u8; 32];
    for (i, word) in h.iter().enumerate() {
        out[i * 4..(i + 1) * 4].copy_from_slice(&word.to_be_bytes());
    }
    out
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn test_ws_accept_rfc6455_vector() {
        // Vector oficial del RFC 6455 §1.3
        let accept = compute_ws_accept("dGhlIHNhbXBsZSBub25jZQ==");
        assert_eq!(accept, "s3pPLMBiTxaQ9kYGzzhZRbK+xOo=");
    }

    #[test]
    fn test_obs_v5_auth_vector() {
        // Vector oficial de la documentación de obs-websocket v5
        let auth = compute_obs_auth(
            "supersecretpassword",
            "lM1GncleQOaCu9lT1yeUZhFYVEixPzm1G3JG3lpO",
            "+IxH4CnCiqpX1rM9scsNynZzbOe4KhDeYcTNS3PDaeY=",
        );
        assert_eq!(auth, "UuptyyhuDg+sYo8gkPLRZ52lw/tXgFAvYxi64qypb6U=");
    }

    #[test]
    fn test_encode_client_frame_masking() {
        let mask = [0x37, 0xfa, 0x21, 0x3d];
        let frame = encode_client_frame_with_mask(0x1, b"Hello", mask);
        assert_eq!(frame[0], 0x81);
        assert_eq!(frame[1], 0x85);
        assert_eq!(&frame[2..6], &mask);
        assert_eq!(&frame[6..], &[0x7f, 0x9f, 0x4d, 0x51, 0x58]);
    }
}
