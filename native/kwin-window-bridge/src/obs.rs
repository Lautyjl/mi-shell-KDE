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
use std::time::{Duration, Instant};

use async_io::{Async, Timer};
use futures_lite::future;
use serde_json::{Value, json};

const WS_GUID: &str = "258EAFA5-E914-47DA-95CA-C5AB0DC85B11";
const MAX_WS_PAYLOAD: usize = 1024 * 1024; // 1 MiB
const MAX_HTTP_HEADER: usize = 16 * 1024; // 16 KiB
const RECONNECT_DELAY: Duration = Duration::from_secs(6);
const AUTH_RETRY_DELAY: Duration = Duration::from_secs(30);
const IO_TIMEOUT: Duration = Duration::from_secs(5);
const LAST_ERROR_TTL: Duration = Duration::from_secs(6);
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
    pub last_error: String,
}

impl Default for ObsStateSnapshot {
    fn default() -> Self {
        Self {
            connected: false,
            recording: false,
            paused: false,
            record_time_ms: 0,
            error: String::new(),
            last_error: String::new(),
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
            "lastError": self.last_error,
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

fn try_drain_event_fd(fd: &OwnedFd) {
    let mut buf = [0u8; 8];
    loop {
        let n = unsafe { libc::read(fd.as_raw_fd(), buf.as_mut_ptr().cast(), buf.len()) };
        if n <= 0 {
            break;
        }
    }
}

async fn wait_event_fd(async_fd: &Async<OwnedFd>) {
    // No consume el contador aquí: el bucle principal drena event_fd ANTES de drenar la cola
    // para impedir cualquier lost wakeup incluso cuando future::or cancela esta rama.
    let _ = async_fd.readable().await;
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

struct WsFrameDecoder {
    buf: Vec<u8>,
    frag_buf: Option<Vec<u8>>,
}

impl WsFrameDecoder {
    fn new(capacity: usize) -> Self {
        Self {
            buf: Vec::with_capacity(capacity),
            frag_buf: None,
        }
    }

    fn push(&mut self, data: &[u8]) {
        self.buf.extend_from_slice(data);
    }

    fn next_frame(&mut self) -> io::Result<Option<WsFrame>> {
        loop {
            if self.buf.len() < 2 {
                return Ok(None);
            }
            let b0 = self.buf[0];
            let b1 = self.buf[1];
            let fin = (b0 & 0x80) != 0;
            let opcode = b0 & 0x0F;
            let masked = (b1 & 0x80) != 0;
            let len_byte = (b1 & 0x7F) as usize;

            let mut offset: usize = 2;
            let payload_len = if len_byte == 126 {
                if self.buf.len() < offset + 2 {
                    return Ok(None);
                }
                let n = u16::from_be_bytes([self.buf[offset], self.buf[offset + 1]]) as usize;
                offset += 2;
                n
            } else if len_byte == 127 {
                if self.buf.len() < offset + 8 {
                    return Ok(None);
                }
                let raw_len = u64::from_be_bytes([
                    self.buf[offset],
                    self.buf[offset + 1],
                    self.buf[offset + 2],
                    self.buf[offset + 3],
                    self.buf[offset + 4],
                    self.buf[offset + 5],
                    self.buf[offset + 6],
                    self.buf[offset + 7],
                ]);
                if raw_len > MAX_WS_PAYLOAD as u64 {
                    return Err(io::Error::new(
                        io::ErrorKind::InvalidData,
                        "frame WS demasiado grande",
                    ));
                }
                offset += 8;
                raw_len as usize
            } else {
                len_byte
            };

            if payload_len > MAX_WS_PAYLOAD {
                return Err(io::Error::new(
                    io::ErrorKind::InvalidData,
                    "payload WS excede el límite",
                ));
            }

            let mask_key = if masked {
                if self.buf.len() < offset + 4 {
                    return Ok(None);
                }
                let m = [
                    self.buf[offset],
                    self.buf[offset + 1],
                    self.buf[offset + 2],
                    self.buf[offset + 3],
                ];
                offset += 4;
                Some(m)
            } else {
                None
            };

            let total_len = offset.saturating_add(payload_len);
            if self.buf.len() < total_len {
                return Ok(None);
            }

            // Solo consumimos bytes del buffer cuando la trama completa ya está disponible
            let mut payload = self.buf[offset..total_len].to_vec();
            self.buf.drain(..total_len);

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
                    return Ok(Some(WsFrame::Close(code)));
                }
                0x9 => return Ok(Some(WsFrame::Ping(payload))),
                0xA => return Ok(Some(WsFrame::Pong)),
                0x1 => {
                    if fin {
                        let text = String::from_utf8(payload).map_err(|_| {
                            io::Error::new(io::ErrorKind::InvalidData, "texto WS no UTF-8")
                        })?;
                        return Ok(Some(WsFrame::Text(text)));
                    }
                    self.frag_buf = Some(payload);
                }
                0x0 => {
                    if let Some(ref mut frag) = self.frag_buf {
                        if frag.len().saturating_add(payload.len()) > MAX_WS_PAYLOAD {
                            return Err(io::Error::new(
                                io::ErrorKind::InvalidData,
                                "mensaje fragmentado excede el límite",
                            ));
                        }
                        frag.extend_from_slice(&payload);
                        if fin {
                            let full = self.frag_buf.take().unwrap_or_default();
                            let text = String::from_utf8(full).map_err(|_| {
                                io::Error::new(io::ErrorKind::InvalidData, "texto WS no UTF-8")
                            })?;
                            return Ok(Some(WsFrame::Text(text)));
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

struct WsConn {
    stream: Async<TcpStream>,
    decoder: WsFrameDecoder,
}

#[derive(Debug, PartialEq, Eq)]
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
            decoder: WsFrameDecoder::new(4096),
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
            self.decoder.push(&tmp[..n]);
        }
        Ok(n)
    }

    fn try_next_frame(&mut self) -> io::Result<Option<WsFrame>> {
        self.decoder.next_frame()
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
        self.stream
            .write_with(|s| io::Write::flush(&mut &*s))
            .await?;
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
                if let Some(pos) = find_subslice(&self.decoder.buf, b"\r\n\r\n") {
                    return Ok(pos + 4);
                }
                if self.decoder.buf.len() > MAX_HTTP_HEADER {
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

        // Conserva en decoder.buf cualquier byte WS que haya llegado pegado al HTTP 101
        let header_bytes: Vec<u8> = self.decoder.buf.drain(..header_end).collect();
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
        with_timeout(IO_TIMEOUT, self.write_all(&frame)).await
    }

    async fn send_json(&self, value: &Value) -> io::Result<()> {
        let text = serde_json::to_string(value)
            .map_err(|_| io::Error::new(io::ErrorKind::InvalidData, "json inválido"))?;
        self.send_frame(0x1, text.as_bytes()).await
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

struct MessageOutcome {
    outgoing: Vec<Value>,
    auth_failed: bool,
    close_conn: bool,
    error_set: bool,
    error_cleared: bool,
}

fn format_obs_request_error(req_type: &str, status: &Value) -> String {
    let label = match req_type {
        "ToggleRecordPause" => "Pausa",
        "StopRecord" => "Detener",
        "ToggleRecord" => "Grabar",
        "GetRecordStatus" => "Estado",
        other if !other.is_empty() => other,
        _ => "OBS",
    };
    let comment = status
        .get("comment")
        .and_then(Value::as_str)
        .map(str::trim)
        .unwrap_or("");
    if !comment.is_empty() {
        let max_chars = 120;
        let short: String = comment.chars().take(max_chars).collect();
        if comment.chars().count() > max_chars {
            return format!("{label}: {short}…");
        }
        return format!("{label}: {short}");
    }
    if let Some(code) = status.get("code").and_then(Value::as_u64) {
        return format!("{label}: código {code}");
    }
    format!("{label}: rechazado por OBS")
}

fn json_u64_lossy(val: Option<&Value>) -> u64 {
    match val {
        Some(v) => v
            .as_u64()
            .or_else(|| v.as_f64().map(|f| if f.is_finite() && f > 0.0 { f as u64 } else { 0 }))
            .unwrap_or(0),
        None => 0,
    }
}

fn apply_obs_message<F>(
    msg: &Value,
    cfg: &ObsConfig,
    state: &mut ObsStateSnapshot,
    last_emitted: &mut Option<ObsStateSnapshot>,
    req_seq: &mut u64,
    emit: &F,
) -> MessageOutcome
where
    F: Fn(&Value),
{
    let mut outcome = MessageOutcome {
        outgoing: Vec::new(),
        auth_failed: false,
        close_conn: false,
        error_set: false,
        error_cleared: false,
    };

    let op = msg.get("op").and_then(Value::as_u64).unwrap_or(999);
    let d = msg.get("d").unwrap_or(&Value::Null);

    match op {
        OP_HELLO => {
            let rpc_version = d.get("rpcVersion").and_then(Value::as_u64).unwrap_or(1);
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
                    outcome.auth_failed = true;
                    outcome.close_conn = true;
                    return outcome;
                }
                Some(compute_obs_auth(&cfg.password, salt, challenge))
            } else {
                None
            };
            outcome.outgoing.push(build_identify(rpc_version, auth));
        }
        OP_IDENTIFIED => {
            state.connected = true;
            state.error.clear();
            state.last_error.clear();
            outcome.error_cleared = true;
            emit_if_changed(last_emitted, state, emit);
            *req_seq += 1;
            outcome
                .outgoing
                .push(build_request("GetRecordStatus", &format!("rs-{req_seq}")));
        }
        OP_REQUEST_RESPONSE => {
            let req_type = d
                .get("requestType")
                .and_then(Value::as_str)
                .unwrap_or("");
            let status = d.get("requestStatus").unwrap_or(&Value::Null);
            let ok = status
                .get("result")
                .and_then(Value::as_bool)
                .unwrap_or(false);
            if ok {
                if req_type == "GetRecordStatus" {
                    if let Some(rd) = d.get("responseData") {
                        let active = rd
                            .get("outputActive")
                            .and_then(Value::as_bool)
                            .unwrap_or(false);
                        state.recording = active;
                        if active {
                            state.paused = rd
                                .get("outputPaused")
                                .and_then(Value::as_bool)
                                .unwrap_or(false);
                            state.record_time_ms = json_u64_lossy(rd.get("outputDuration"));
                        } else {
                            state.paused = false;
                            state.record_time_ms = 0;
                        }
                        emit_if_changed(last_emitted, state, emit);
                    }
                } else if matches!(
                    req_type,
                    "StopRecord" | "ToggleRecord" | "ToggleRecordPause"
                ) {
                    if !state.last_error.is_empty() {
                        state.last_error.clear();
                        outcome.error_cleared = true;
                        emit_if_changed(last_emitted, state, emit);
                    }
                    // Doble seguro de sincronización: confirma estado real con OBS
                    *req_seq += 1;
                    outcome
                        .outgoing
                        .push(build_request("GetRecordStatus", &format!("rs-{req_seq}")));
                }
            } else {
                // Reporta rechazos explícitos de OBS (ej. pausa no soportada por el perfil de salida)
                state.last_error = format_obs_request_error(req_type, status);
                outcome.error_set = true;
                emit_if_changed(last_emitted, state, emit);
                if matches!(
                    req_type,
                    "StopRecord" | "ToggleRecord" | "ToggleRecordPause"
                ) {
                    *req_seq += 1;
                    outcome
                        .outgoing
                        .push(build_request("GetRecordStatus", &format!("rs-{req_seq}")));
                }
            }
        }
        OP_EVENT => {
            let ev_type = d.get("eventType").and_then(Value::as_str).unwrap_or("");
            if ev_type == "RecordStateChanged"
                && let Some(ed) = d.get("eventData")
            {
                let output_state = ed
                    .get("outputState")
                    .and_then(Value::as_str)
                    .unwrap_or("");
                let output_active = ed.get("outputActive").and_then(Value::as_bool);
                let mut should_sync_status = true;

                match output_state {
                    "OBS_WEBSOCKET_OUTPUT_STARTING" => {
                        if output_active == Some(true) {
                            state.recording = true;
                            state.paused = false;
                        } else {
                            state.recording = false;
                            state.paused = false;
                            state.record_time_ms = 0;
                        }
                        should_sync_status = false;
                    }
                    "OBS_WEBSOCKET_OUTPUT_STARTED" => {
                        state.recording = true;
                        state.paused = false;
                        state.record_time_ms = 0;
                    }
                    "OBS_WEBSOCKET_OUTPUT_PAUSED" => {
                        state.recording = true;
                        state.paused = true;
                    }
                    "OBS_WEBSOCKET_OUTPUT_RESUMED" => {
                        state.recording = true;
                        state.paused = false;
                    }
                    "OBS_WEBSOCKET_OUTPUT_STOPPING" => {
                        state.recording = false;
                        state.paused = false;
                        state.record_time_ms = 0;
                        // Evita que GetRecordStatus devuelva outputActive=true mientras OBS cierra el archivo
                        should_sync_status = false;
                    }
                    "OBS_WEBSOCKET_OUTPUT_STOPPED" => {
                        state.recording = false;
                        state.paused = false;
                        state.record_time_ms = 0;
                    }
                    _ => {
                        if let Some(active) = output_active {
                            state.recording = active;
                            if !active {
                                state.paused = false;
                                state.record_time_ms = 0;
                            }
                        }
                    }
                }

                emit_if_changed(last_emitted, state, emit);
                if should_sync_status {
                    *req_seq += 1;
                    outcome
                        .outgoing
                        .push(build_request("GetRecordStatus", &format!("rs-{req_seq}")));
                }
            }
        }
        _ => {}
    }

    outcome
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

        // Drena event_fd ANTES de leer config y drenar comandos pendientes sin conexión activa
        try_drain_event_fd(event_async.get_ref());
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
        let mut last_error_until: Option<Instant> = None;

        enum SessionEvent {
            Wake,
            ReadMore(io::Result<usize>),
            ErrorExpire,
        }

        'session: loop {
            if is_closing() {
                let _ = ws.send_frame(0x8, &[]).await;
                return;
            }

            // Limpia automáticamente lastError tras unos segundos si no llegó una acción exitosa
            if let Some(deadline) = last_error_until
                && Instant::now() >= deadline
            {
                last_error_until = None;
                if !state.last_error.is_empty() {
                    state.last_error.clear();
                    emit_if_changed(&mut last_emitted, &state, &emit);
                }
            }

            // Procesa TODAS las tramas completas ya disponibles en el buffer persistente
            loop {
                let next = match ws.try_next_frame() {
                    Ok(frame) => frame,
                    Err(_) => break 'session,
                };
                let Some(frame) = next else {
                    break;
                };
                match frame {
                    WsFrame::Ping(data) => {
                        if ws.send_frame(0xA, &data).await.is_err() {
                            break 'session;
                        }
                    }
                    WsFrame::Pong => {}
                    WsFrame::Close(code) => {
                        if code == Some(CLOSE_AUTH_FAILED) {
                            auth_failed = true;
                        }
                        break 'session;
                    }
                    WsFrame::Text(text) => {
                        let Ok(msg) = serde_json::from_str::<Value>(&text) else {
                            continue;
                        };
                        let outcome = apply_obs_message(
                            &msg,
                            &cfg,
                            &mut state,
                            &mut last_emitted,
                            &mut req_seq,
                            &emit,
                        );
                        if outcome.error_set {
                            last_error_until = Some(Instant::now() + LAST_ERROR_TTL);
                        } else if outcome.error_cleared {
                            last_error_until = None;
                        }
                        if outcome.auth_failed {
                            auth_failed = true;
                        }
                        if outcome.close_conn {
                            let _ = ws.send_frame(0x8, &[]).await;
                            break 'session;
                        }
                        for payload in outcome.outgoing {
                            if ws.send_json(&payload).await.is_err() {
                                break 'session;
                            }
                        }
                    }
                }
            }

            // Drena event_fd ANTES de drenar la cola de comandos: si llega un comando nuevo
            // entre drain_commands() y wait_event_fd(), event_fd quedará legible (>0) y no
            // habrá lost wakeup aunque el socket TCP esté completamente inactivo.
            try_drain_event_fd(event_async.get_ref());
            let pending_cmds = handle.drain_commands();
            if !pending_cmds.is_empty() {
                for cmd in pending_cmds {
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
                                if ws
                                    .send_json(&build_request(
                                        "ToggleRecord",
                                        &format!("tr-{req_seq}"),
                                    ))
                                    .await
                                    .is_err()
                                {
                                    break 'session;
                                }
                            }
                        }
                        ObsCommand::TogglePause => {
                            if state.connected {
                                req_seq += 1;
                                if ws
                                    .send_json(&build_request(
                                        "ToggleRecordPause",
                                        &format!("tp-{req_seq}"),
                                    ))
                                    .await
                                    .is_err()
                                {
                                    break 'session;
                                }
                            }
                        }
                        ObsCommand::StopRecord => {
                            if state.connected {
                                req_seq += 1;
                                if ws
                                    .send_json(&build_request(
                                        "StopRecord",
                                        &format!("sr-{req_seq}"),
                                    ))
                                    .await
                                    .is_err()
                                {
                                    break 'session;
                                }
                            }
                        }
                    }
                }
                if reconfigured {
                    let _ = ws.send_frame(0x8, &[]).await;
                    break 'session;
                }
                // Re-verifica tramas/comandos antes de dormir
                continue 'session;
            }

            // read_more() es cancel-safe: solo agrega bytes al buffer persistente cuando hay lectura.
            // Prioriza Wake sobre ReadMore para que tráfico entrante continuo nunca postergue comandos.
            let ev = {
                let w = async {
                    wait_event_fd(&event_async).await;
                    SessionEvent::Wake
                };
                let r = async { SessionEvent::ReadMore(ws.read_more().await) };
                let t = async {
                    match last_error_until {
                        Some(deadline) => {
                            Timer::at(deadline).await;
                            SessionEvent::ErrorExpire
                        }
                        None => future::pending().await,
                    }
                };
                future::or(w, future::or(r, t)).await
            };

            match ev {
                SessionEvent::Wake | SessionEvent::ErrorExpire => {
                    // Se atiende al inicio de 'session
                }
                SessionEvent::ReadMore(Ok(0)) | SessionEvent::ReadMore(Err(_)) => {
                    break;
                }
                SessionEvent::ReadMore(Ok(_)) => {
                    // El bucle externo drenará todas las tramas completas del buffer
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
                last_error: String::new(),
            };
            emit_if_changed(&mut last_emitted, &err_state, &emit);
            let _ = sleep_or_wake(AUTH_RETRY_DELAY, &event_async).await;
            continue;
        }

        // Siempre resetea el estado al perder o reiniciar la conexión con OBS
        let down = ObsStateSnapshot::default();
        emit_if_changed(&mut last_emitted, &down, &emit);
        if !reconfigured {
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
    use std::io::{Read, Write};
    use std::net::TcpListener;
    use std::sync::atomic::{AtomicBool, Ordering};
    use std::thread;

    fn encode_server_frame(fin: bool, opcode: u8, payload: &[u8]) -> Vec<u8> {
        let mut frame = Vec::with_capacity(payload.len() + 10);
        frame.push((if fin { 0x80 } else { 0x00 }) | (opcode & 0x0F));
        let len = payload.len();
        if len <= 125 {
            frame.push(len as u8);
        } else if len <= 65535 {
            frame.push(126);
            frame.extend_from_slice(&(len as u16).to_be_bytes());
        } else {
            frame.push(127);
            frame.extend_from_slice(&(len as u64).to_be_bytes());
        }
        frame.extend_from_slice(payload);
        frame
    }

    fn read_http_handshake(stream: &mut TcpStream) -> String {
        let mut buf = Vec::new();
        let mut tmp = [0u8; 512];
        loop {
            let n = stream.read(&mut tmp).expect("read handshake");
            assert!(n > 0, "unexpected EOF in server handshake");
            buf.extend_from_slice(&tmp[..n]);
            if find_subslice(&buf, b"\r\n\r\n").is_some() {
                break;
            }
        }
        let text = String::from_utf8(buf).expect("utf8 handshake");
        for line in text.split("\r\n") {
            if let Some((name, val)) = line.split_once(':')
                && name.trim().eq_ignore_ascii_case("sec-websocket-key")
            {
                return val.trim().to_string();
            }
        }
        panic!("missing Sec-WebSocket-Key");
    }

    fn read_client_frame(stream: &mut TcpStream) -> (u8, Vec<u8>) {
        let mut hdr = [0u8; 2];
        stream.read_exact(&mut hdr).expect("read client hdr");
        let opcode = hdr[0] & 0x0F;
        let masked = (hdr[1] & 0x80) != 0;
        assert!(masked, "client frames must be masked per RFC 6455");
        let len_byte = hdr[1] & 0x7F;
        let len = if len_byte == 126 {
            let mut ext = [0u8; 2];
            stream.read_exact(&mut ext).expect("read ext16");
            u16::from_be_bytes(ext) as usize
        } else if len_byte == 127 {
            let mut ext = [0u8; 8];
            stream.read_exact(&mut ext).expect("read ext64");
            u64::from_be_bytes(ext) as usize
        } else {
            len_byte as usize
        };
        let mut mask = [0u8; 4];
        stream.read_exact(&mut mask).expect("read mask");
        let mut payload = vec![0u8; len];
        if len > 0 {
            stream.read_exact(&mut payload).expect("read payload");
            for (i, b) in payload.iter_mut().enumerate() {
                *b ^= mask[i & 3];
            }
        }
        (opcode, payload)
    }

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

    #[test]
    fn test_decoder_concatenated_ext16_ping_and_fragmented() {
        let mut decoder = WsFrameDecoder::new(256);

        let long_path = format!("/home/lixn/Vídeos/grabaciones/{}.mkv", "clip_obs_33_".repeat(12));
        let stop_resp = json!({
            "op": OP_REQUEST_RESPONSE,
            "d": {
                "requestType": "StopRecord",
                "requestId": "sr-1",
                "requestStatus": { "result": true, "code": 100 },
                "responseData": { "outputPath": long_path }
            }
        })
        .to_string();
        let stopping_ev = json!({
            "op": OP_EVENT,
            "d": {
                "eventType": "RecordStateChanged",
                "eventIntent": EVENT_SUB_OUTPUTS,
                "eventData": {
                    "outputActive": true,
                    "outputState": "OBS_WEBSOCKET_OUTPUT_STOPPING"
                }
            }
        })
        .to_string();
        let stopped_ev = json!({
            "op": OP_EVENT,
            "d": {
                "eventType": "RecordStateChanged",
                "eventIntent": EVENT_SUB_OUTPUTS,
                "eventData": {
                    "outputActive": false,
                    "outputState": "OBS_WEBSOCKET_OUTPUT_STOPPED",
                    "outputPath": long_path
                }
            }
        })
        .to_string();
        assert!(stopped_ev.len() > 125, "el evento STOPPED debe usar longitud extendida 126");

        let (frag_a, frag_b) = stopped_ev.as_bytes().split_at(45);
        let mut stream = Vec::new();
        stream.extend_from_slice(&encode_server_frame(true, 0x1, stop_resp.as_bytes()));
        stream.extend_from_slice(&encode_server_frame(true, 0x1, stopping_ev.as_bytes()));
        stream.extend_from_slice(&encode_server_frame(false, 0x1, frag_a));
        stream.extend_from_slice(&encode_server_frame(true, 0x9, b"obs-ping"));
        stream.extend_from_slice(&encode_server_frame(true, 0x0, frag_b));

        // Alimentación fragmentada (chunks pequeños) para probar buffer persistente sin pérdida
        let mut decoded = Vec::new();
        for chunk in stream.chunks(7) {
            decoder.push(chunk);
            while let Some(frame) = decoder.next_frame().expect("decode frame") {
                decoded.push(frame);
            }
        }

        assert_eq!(decoded.len(), 4);
        assert_eq!(decoded[0], WsFrame::Text(stop_resp));
        assert_eq!(decoded[1], WsFrame::Text(stopping_ev));
        assert_eq!(decoded[2], WsFrame::Ping(b"obs-ping".to_vec()));
        assert_eq!(decoded[3], WsFrame::Text(stopped_ev));
    }

    #[test]
    fn test_decoder_ext64_frame() {
        let mut decoder = WsFrameDecoder::new(256);
        let body = "x".repeat(200);
        let mut raw = vec![0x81, 127];
        raw.extend_from_slice(&(body.len() as u64).to_be_bytes());
        raw.extend_from_slice(body.as_bytes());
        decoder.push(&raw);
        let frame = decoder.next_frame().expect("decode ext64");
        assert_eq!(frame, Some(WsFrame::Text(body)));
        assert_eq!(decoder.next_frame().expect("empty"), None);
    }

    #[test]
    fn test_e2e_obs_stop_concatenated_ping_and_sync() {
        let listener = TcpListener::bind("127.0.0.1:0").expect("bind mock obs");
        let port = listener.local_addr().expect("local addr").port();

        let server = thread::spawn(move || {
            let (mut sock, _) = listener.accept().expect("accept");
            sock.set_read_timeout(Some(Duration::from_secs(5))).ok();
            let ws_key = read_http_handshake(&mut sock);
            let accept = compute_ws_accept(&ws_key);
            let http_resp = format!(
                "HTTP/1.1 101 Switching Protocols\r\n\
                 Upgrade: websocket\r\n\
                 Connection: Upgrade\r\n\
                 Sec-WebSocket-Accept: {accept}\r\n\
                 \r\n"
            );
            // Envía HTTP 101 + Hello pegados en el mismo paquete
            let hello = json!({
                "op": OP_HELLO,
                "d": { "rpcVersion": 1, "obsWebSocketVersion": "5.5.0" }
            })
            .to_string();
            let mut first = http_resp.into_bytes();
            first.extend_from_slice(&encode_server_frame(true, 0x1, hello.as_bytes()));
            sock.write_all(&first).expect("write 101+hello");

            // 1. Verifica Identify y suscripción a Outputs (bit 6 = 64)
            let (op, payload) = read_client_frame(&mut sock);
            assert_eq!(op, 0x1);
            let identify: Value = serde_json::from_slice(&payload).expect("identify json");
            assert_eq!(identify["op"], OP_IDENTIFY);
            let subs = identify["d"]["eventSubscriptions"].as_u64().unwrap_or(0);
            assert_ne!(subs & (EVENT_SUB_OUTPUTS as u64), 0);

            // 2. Envía Identified
            let identified = json!({ "op": OP_IDENTIFIED, "d": { "negotiatedRpcVersion": 1 } }).to_string();
            sock.write_all(&encode_server_frame(true, 0x1, identified.as_bytes()))
                .expect("write identified");

            // 3. Responde GetRecordStatus inicial con grabación activa
            let (op, payload) = read_client_frame(&mut sock);
            assert_eq!(op, 0x1);
            let req: Value = serde_json::from_slice(&payload).expect("req json");
            assert_eq!(req["d"]["requestType"], "GetRecordStatus");
            let status_rec = json!({
                "op": OP_REQUEST_RESPONSE,
                "d": {
                    "requestType": "GetRecordStatus",
                    "requestId": req["d"]["requestId"],
                    "requestStatus": { "result": true, "code": 100 },
                    "responseData": {
                        "outputActive": true,
                        "outputPaused": false,
                        "outputDuration": 42000
                    }
                }
            })
            .to_string();
            sock.write_all(&encode_server_frame(true, 0x1, status_rec.as_bytes()))
                .expect("write status_rec");

            // 4. Recibe StopRecord desde el cliente
            let (op, payload) = read_client_frame(&mut sock);
            assert_eq!(op, 0x1);
            let stop_req: Value = serde_json::from_slice(&payload).expect("stop req");
            assert_eq!(stop_req["d"]["requestType"], "StopRecord");

            // 5. Envía TODO concatenado en un solo write TCP:
            //    StopRecord Response (>125B) + Ping + STOPPING + STOPPED (>125B)
            let long_path = format!("/home/lixn/Vídeos/OBS/{}.mkv", "grabacion_en_vivo_".repeat(10));
            let stop_resp = json!({
                "op": OP_REQUEST_RESPONSE,
                "d": {
                    "requestType": "StopRecord",
                    "requestId": stop_req["d"]["requestId"],
                    "requestStatus": { "result": true, "code": 100 },
                    "responseData": { "outputPath": long_path }
                }
            })
            .to_string();
            let stopping = json!({
                "op": OP_EVENT,
                "d": {
                    "eventType": "RecordStateChanged",
                    "eventIntent": EVENT_SUB_OUTPUTS,
                    "eventData": {
                        "outputActive": true,
                        "outputState": "OBS_WEBSOCKET_OUTPUT_STOPPING"
                    }
                }
            })
            .to_string();
            let stopped = json!({
                "op": OP_EVENT,
                "d": {
                    "eventType": "RecordStateChanged",
                    "eventIntent": EVENT_SUB_OUTPUTS,
                    "eventData": {
                        "outputActive": false,
                        "outputState": "OBS_WEBSOCKET_OUTPUT_STOPPED",
                        "outputPath": long_path
                    }
                }
            })
            .to_string();
            assert!(stop_resp.len() > 125 && stopped.len() > 125);

            let mut burst = Vec::new();
            burst.extend_from_slice(&encode_server_frame(true, 0x1, stop_resp.as_bytes()));
            burst.extend_from_slice(&encode_server_frame(true, 0x9, b"keepalive"));
            burst.extend_from_slice(&encode_server_frame(true, 0x1, stopping.as_bytes()));
            burst.extend_from_slice(&encode_server_frame(true, 0x1, stopped.as_bytes()));
            sock.write_all(&burst).expect("write burst");

            // 6. El cliente debe responder Pong con el mismo payload y enviar GetRecordStatus
            let mut got_pong = false;
            let mut sync_count = 0usize;
            for _ in 0..3 {
                let (op, payload) = read_client_frame(&mut sock);
                if op == 0xA {
                    assert_eq!(payload, b"keepalive");
                    got_pong = true;
                } else if op == 0x1 {
                    let msg: Value = serde_json::from_slice(&payload).expect("sync req");
                    assert_eq!(msg["d"]["requestType"], "GetRecordStatus");
                    sync_count += 1;
                    let resp = json!({
                        "op": OP_REQUEST_RESPONSE,
                        "d": {
                            "requestType": "GetRecordStatus",
                            "requestId": msg["d"]["requestId"],
                            "requestStatus": { "result": true, "code": 100 },
                            "responseData": {
                                "outputActive": false,
                                "outputPaused": false,
                                "outputDuration": 0
                            }
                        }
                    })
                    .to_string();
                    sock.write_all(&encode_server_frame(true, 0x1, resp.as_bytes()))
                        .expect("write sync resp");
                }
            }
            assert!(got_pong, "cliente no respondió Pong");
            assert_eq!(sync_count, 2, "debe confirmar con GetRecordStatus tras StopRecord y STOPPED");
        });

        let handle = ObsHandle::new().expect("obs handle");
        handle.update_config(ObsConfig {
            host: "127.0.0.1".to_string(),
            port,
            password: String::new(),
            enabled: true,
        });

        let closing = Arc::new(AtomicBool::new(false));
        let stop_sent = Arc::new(AtomicBool::new(false));
        let emitted: Arc<Mutex<Vec<Value>>> = Arc::new(Mutex::new(Vec::new()));

        let closing_check = Arc::clone(&closing);
        let closing_emit = Arc::clone(&closing);
        let stop_sent_c = Arc::clone(&stop_sent);
        let emitted_c = Arc::clone(&emitted);
        let handle_c = handle.clone();

        future::block_on(obs_loop(
            handle_c,
            || closing_check.load(Ordering::Acquire),
            move |val| {
                emitted_c.lock().expect("lock").push(val.clone());
                if val["recording"] == true && !stop_sent_c.swap(true, Ordering::SeqCst) {
                    handle.stop_record();
                } else if stop_sent_c.load(Ordering::SeqCst) && val["recording"] == false {
                    closing_emit.store(true, Ordering::Release);
                }
            },
        ));

        server.join().expect("server thread");

        let events = emitted.lock().expect("events").clone();
        assert!(events.len() >= 3, "eventos insuficientes: {events:?}");
        let last = events.last().expect("last");
        assert_eq!(last["type"], "obs");
        assert_eq!(last["connected"], true);
        assert_eq!(last["recording"], false);
        assert_eq!(last["paused"], false);
        assert_eq!(last["recordTimeMs"], 0);
    }

    #[test]
    fn test_e2e_abrupt_disconnect_resets_recording_state() {
        let listener = TcpListener::bind("127.0.0.1:0").expect("bind mock obs");
        let port = listener.local_addr().expect("local addr").port();

        let server = thread::spawn(move || {
            let (mut sock, _) = listener.accept().expect("accept");
            let ws_key = read_http_handshake(&mut sock);
            let accept = compute_ws_accept(&ws_key);
            let http_resp = format!(
                "HTTP/1.1 101 Switching Protocols\r\n\
                 Upgrade: websocket\r\n\
                 Connection: Upgrade\r\n\
                 Sec-WebSocket-Accept: {accept}\r\n\
                 \r\n"
            );
            sock.write_all(http_resp.as_bytes()).expect("write 101");
            let hello = json!({ "op": OP_HELLO, "d": { "rpcVersion": 1 } }).to_string();
            sock.write_all(&encode_server_frame(true, 0x1, hello.as_bytes()))
                .expect("write hello");
            let _ = read_client_frame(&mut sock); // Identify
            let identified = json!({ "op": OP_IDENTIFIED, "d": { "negotiatedRpcVersion": 1 } }).to_string();
            sock.write_all(&encode_server_frame(true, 0x1, identified.as_bytes()))
                .expect("write identified");
            let (_, req_bytes) = read_client_frame(&mut sock);
            let req: Value = serde_json::from_slice(&req_bytes).expect("req");
            let status_rec = json!({
                "op": OP_REQUEST_RESPONSE,
                "d": {
                    "requestType": "GetRecordStatus",
                    "requestId": req["d"]["requestId"],
                    "requestStatus": { "result": true, "code": 100 },
                    "responseData": {
                        "outputActive": true,
                        "outputPaused": false,
                        "outputDuration": 15000
                    }
                }
            })
            .to_string();
            sock.write_all(&encode_server_frame(true, 0x1, status_rec.as_bytes()))
                .expect("write status");
            // Cierra abruptamente el socket TCP sin trama Close mientras graba
            drop(sock);
        });

        let handle = ObsHandle::new().expect("obs handle");
        handle.update_config(ObsConfig {
            host: "127.0.0.1".to_string(),
            port,
            password: String::new(),
            enabled: true,
        });

        let closing = Arc::new(AtomicBool::new(false));
        let saw_recording = Arc::new(AtomicBool::new(false));
        let emitted: Arc<Mutex<Vec<Value>>> = Arc::new(Mutex::new(Vec::new()));

        let closing_check = Arc::clone(&closing);
        let closing_emit = Arc::clone(&closing);
        let saw_recording_c = Arc::clone(&saw_recording);
        let emitted_c = Arc::clone(&emitted);

        future::block_on(obs_loop(
            handle,
            || closing_check.load(Ordering::Acquire),
            move |val| {
                emitted_c.lock().expect("lock").push(val.clone());
                if val["recording"] == true {
                    saw_recording_c.store(true, Ordering::SeqCst);
                } else if saw_recording_c.load(Ordering::SeqCst) && val["connected"] == false {
                    closing_emit.store(true, Ordering::Release);
                }
            },
        ));

        server.join().expect("server thread");

        let events = emitted.lock().expect("events").clone();
        let last = events.last().expect("last");
        assert_eq!(last["type"], "obs");
        assert_eq!(last["connected"], false);
        assert_eq!(last["recording"], false);
        assert_eq!(last["paused"], false);
        assert_eq!(last["recordTimeMs"], 0);
    }

    #[test]
    fn test_idle_socket_dispatches_pause_and_stop_immediately() {
        let listener = TcpListener::bind("127.0.0.1:0").expect("bind mock obs");
        let port = listener.local_addr().expect("local addr").port();

        let (pause_sent_tx, pause_sent_rx) = std::sync::mpsc::channel::<Instant>();
        let (stop_sent_tx, stop_sent_rx) = std::sync::mpsc::channel::<Instant>();
        let (ready_tx, ready_rx) = std::sync::mpsc::channel::<()>();

        let server = thread::spawn(move || {
            let (mut sock, _) = listener.accept().expect("accept");
            sock.set_read_timeout(Some(Duration::from_secs(5))).ok();
            let ws_key = read_http_handshake(&mut sock);
            let accept = compute_ws_accept(&ws_key);
            let http_resp = format!(
                "HTTP/1.1 101 Switching Protocols\r\n\
                 Upgrade: websocket\r\n\
                 Connection: Upgrade\r\n\
                 Sec-WebSocket-Accept: {accept}\r\n\
                 \r\n"
            );
            sock.write_all(http_resp.as_bytes()).expect("write 101");
            let hello = json!({ "op": OP_HELLO, "d": { "rpcVersion": 1 } }).to_string();
            sock.write_all(&encode_server_frame(true, 0x1, hello.as_bytes()))
                .expect("write hello");
            let _ = read_client_frame(&mut sock); // Identify
            let identified =
                json!({ "op": OP_IDENTIFIED, "d": { "negotiatedRpcVersion": 1 } }).to_string();
            sock.write_all(&encode_server_frame(true, 0x1, identified.as_bytes()))
                .expect("write identified");
            let (_, req_bytes) = read_client_frame(&mut sock);
            let req: Value = serde_json::from_slice(&req_bytes).expect("req");
            let status_rec = json!({
                "op": OP_REQUEST_RESPONSE,
                "d": {
                    "requestType": "GetRecordStatus",
                    "requestId": req["d"]["requestId"],
                    "requestStatus": { "result": true, "code": 100 },
                    "responseData": {
                        "outputActive": true,
                        "outputPaused": false,
                        "outputDuration": 5000
                    }
                }
            })
            .to_string();
            sock.write_all(&encode_server_frame(true, 0x1, status_rec.as_bytes()))
                .expect("write status");
            // A partir de acá el socket queda completamente inactivo (cero tráfico entrante)
            ready_tx.send(()).expect("signal ready");

            // 1. Debe llegar ToggleRecordPause en <100 ms sin tráfico entrante
            let (op1, payload1) = read_client_frame(&mut sock);
            let pause_recv_at = Instant::now();
            let pause_sent_at = pause_sent_rx.recv().expect("pause sent ts");
            assert_eq!(op1, 0x1);
            let pause_msg: Value = serde_json::from_slice(&payload1).expect("pause json");
            assert_eq!(pause_msg["d"]["requestType"], "ToggleRecordPause");
            let pause_latency = pause_recv_at.saturating_duration_since(pause_sent_at);
            assert!(
                pause_latency < Duration::from_millis(100),
                "ToggleRecordPause demoró demasiado en socket inactivo: {pause_latency:?}"
            );

            // 2. Sigue sin haber tráfico entrante; ahora debe llegar StopRecord en <100 ms
            let (op2, payload2) = read_client_frame(&mut sock);
            let stop_recv_at = Instant::now();
            let stop_sent_at = stop_sent_rx.recv().expect("stop sent ts");
            assert_eq!(op2, 0x1);
            let stop_msg: Value = serde_json::from_slice(&payload2).expect("stop json");
            assert_eq!(stop_msg["d"]["requestType"], "StopRecord");
            let stop_latency = stop_recv_at.saturating_duration_since(stop_sent_at);
            assert!(
                stop_latency < Duration::from_millis(100),
                "StopRecord demoró demasiado en socket inactivo: {stop_latency:?}"
            );
        });

        let handle = ObsHandle::new().expect("obs handle");
        handle.update_config(ObsConfig {
            host: "127.0.0.1".to_string(),
            port,
            password: String::new(),
            enabled: true,
        });

        let closing = Arc::new(AtomicBool::new(false));
        let closing_check = Arc::clone(&closing);
        let closing_driver = Arc::clone(&closing);
        let handle_driver = handle.clone();

        let driver = thread::spawn(move || {
            ready_rx.recv().expect("wait ready");
            // Deja que obs_loop entre claramente a esperar I/O sobre el socket inactivo
            thread::sleep(Duration::from_millis(150));
            let t_pause = Instant::now();
            handle_driver.toggle_pause();
            pause_sent_tx.send(t_pause).expect("send pause ts");

            thread::sleep(Duration::from_millis(120));
            let t_stop = Instant::now();
            handle_driver.stop_record();
            stop_sent_tx.send(t_stop).expect("send stop ts");

            thread::sleep(Duration::from_millis(60));
            closing_driver.store(true, Ordering::Release);
            handle_driver.wake();
        });

        future::block_on(obs_loop(
            handle,
            || closing_check.load(Ordering::Acquire),
            |_| {},
        ));

        driver.join().expect("driver thread");
        server.join().expect("server thread");
    }

    #[test]
    fn test_idle_socket_first_command_stop_record_immediate() {
        let listener = TcpListener::bind("127.0.0.1:0").expect("bind mock obs");
        let port = listener.local_addr().expect("local addr").port();

        let (stop_sent_tx, stop_sent_rx) = std::sync::mpsc::channel::<Instant>();
        let (ready_tx, ready_rx) = std::sync::mpsc::channel::<()>();

        let server = thread::spawn(move || {
            let (mut sock, _) = listener.accept().expect("accept");
            sock.set_read_timeout(Some(Duration::from_secs(5))).ok();
            let ws_key = read_http_handshake(&mut sock);
            let accept = compute_ws_accept(&ws_key);
            let http_resp = format!(
                "HTTP/1.1 101 Switching Protocols\r\n\
                 Upgrade: websocket\r\n\
                 Connection: Upgrade\r\n\
                 Sec-WebSocket-Accept: {accept}\r\n\
                 \r\n"
            );
            sock.write_all(http_resp.as_bytes()).expect("write 101");
            let hello = json!({ "op": OP_HELLO, "d": { "rpcVersion": 1 } }).to_string();
            sock.write_all(&encode_server_frame(true, 0x1, hello.as_bytes()))
                .expect("write hello");
            let _ = read_client_frame(&mut sock); // Identify
            let identified =
                json!({ "op": OP_IDENTIFIED, "d": { "negotiatedRpcVersion": 1 } }).to_string();
            sock.write_all(&encode_server_frame(true, 0x1, identified.as_bytes()))
                .expect("write identified");
            let (_, req_bytes) = read_client_frame(&mut sock);
            let req: Value = serde_json::from_slice(&req_bytes).expect("req");
            let status_rec = json!({
                "op": OP_REQUEST_RESPONSE,
                "d": {
                    "requestType": "GetRecordStatus",
                    "requestId": req["d"]["requestId"],
                    "requestStatus": { "result": true, "code": 100 },
                    "responseData": {
                        "outputActive": true,
                        "outputPaused": false,
                        "outputDuration": 12000
                    }
                }
            })
            .to_string();
            sock.write_all(&encode_server_frame(true, 0x1, status_rec.as_bytes()))
                .expect("write status");
            // Socket completamente inactivo antes del primer comando StopRecord
            ready_tx.send(()).expect("signal ready");

            // El primer comando StopRecord debe escribirse y flushearse inmediatamente sin un segundo wake
            let (op, payload) = read_client_frame(&mut sock);
            let recv_at = Instant::now();
            let sent_at = stop_sent_rx.recv().expect("stop sent ts");
            assert_eq!(op, 0x1);
            let stop_msg: Value = serde_json::from_slice(&payload).expect("stop json");
            assert_eq!(stop_msg["d"]["requestType"], "StopRecord");
            let latency = recv_at.saturating_duration_since(sent_at);
            assert!(
                latency < Duration::from_millis(100),
                "Primer StopRecord en socket inactivo demoró demasiado: {latency:?}"
            );

            // Responde StopRecord OK + STOPPED y atiende la revalidación de estado
            let stop_ok = json!({
                "op": OP_REQUEST_RESPONSE,
                "d": {
                    "requestType": "StopRecord",
                    "requestId": stop_msg["d"]["requestId"],
                    "requestStatus": { "result": true, "code": 100 },
                    "responseData": { "outputPath": "/tmp/first_click.mkv" }
                }
            })
            .to_string();
            let stopped_ev = json!({
                "op": OP_EVENT,
                "d": {
                    "eventType": "RecordStateChanged",
                    "eventIntent": EVENT_SUB_OUTPUTS,
                    "eventData": {
                        "outputActive": false,
                        "outputState": "OBS_WEBSOCKET_OUTPUT_STOPPED"
                    }
                }
            })
            .to_string();
            let mut reply = encode_server_frame(true, 0x1, stop_ok.as_bytes());
            reply.extend_from_slice(&encode_server_frame(true, 0x1, stopped_ev.as_bytes()));
            sock.write_all(&reply).expect("write stop_ok+stopped");
        });

        let handle = ObsHandle::new().expect("obs handle");
        handle.update_config(ObsConfig {
            host: "127.0.0.1".to_string(),
            port,
            password: String::new(),
            enabled: true,
        });

        let closing = Arc::new(AtomicBool::new(false));
        let closing_check = Arc::clone(&closing);
        let closing_emit = Arc::clone(&closing);
        let emitted: Arc<Mutex<Vec<Value>>> = Arc::new(Mutex::new(Vec::new()));
        let emitted_c = Arc::clone(&emitted);
        let sent_stop = Arc::new(AtomicBool::new(false));
        let sent_stop_emit = Arc::clone(&sent_stop);
        let handle_driver = handle.clone();

        let driver = thread::spawn(move || {
            ready_rx.recv().expect("wait ready");
            thread::sleep(Duration::from_millis(180));
            let t_stop = Instant::now();
            sent_stop.store(true, Ordering::SeqCst);
            handle_driver.stop_record();
            stop_sent_tx.send(t_stop).expect("send stop ts");
        });

        future::block_on(obs_loop(
            handle,
            || closing_check.load(Ordering::Acquire),
            move |val| {
                emitted_c.lock().expect("lock").push(val.clone());
                if sent_stop_emit.load(Ordering::SeqCst) && val["recording"] == false {
                    closing_emit.store(true, Ordering::Release);
                }
            },
        ));

        driver.join().expect("driver thread");
        server.join().expect("server thread");

        let events = emitted.lock().expect("events").clone();
        assert!(events.iter().any(|e| e["recording"] == true));
        assert_eq!(events.last().expect("last")["recording"], false);
    }

    #[test]
    fn test_failed_request_response_exposes_last_error_and_resyncs() {
        // Verifica respaldo por código cuando OBS no envía comment
        let err_code_only = format_obs_request_error(
            "ToggleRecordPause",
            &json!({ "result": false, "code": 502 }),
        );
        assert_eq!(err_code_only, "Pausa: código 502");

        let listener = TcpListener::bind("127.0.0.1:0").expect("bind mock obs");
        let port = listener.local_addr().expect("local addr").port();

        let server = thread::spawn(move || {
            let (mut sock, _) = listener.accept().expect("accept");
            sock.set_read_timeout(Some(Duration::from_secs(5))).ok();
            let ws_key = read_http_handshake(&mut sock);
            let accept = compute_ws_accept(&ws_key);
            let http_resp = format!(
                "HTTP/1.1 101 Switching Protocols\r\n\
                 Upgrade: websocket\r\n\
                 Connection: Upgrade\r\n\
                 Sec-WebSocket-Accept: {accept}\r\n\
                 \r\n"
            );
            sock.write_all(http_resp.as_bytes()).expect("write 101");
            let hello = json!({ "op": OP_HELLO, "d": { "rpcVersion": 1 } }).to_string();
            sock.write_all(&encode_server_frame(true, 0x1, hello.as_bytes()))
                .expect("write hello");
            let _ = read_client_frame(&mut sock); // Identify
            let identified =
                json!({ "op": OP_IDENTIFIED, "d": { "negotiatedRpcVersion": 1 } }).to_string();
            sock.write_all(&encode_server_frame(true, 0x1, identified.as_bytes()))
                .expect("write identified");

            // GetRecordStatus inicial -> grabando
            let (_, req_bytes) = read_client_frame(&mut sock);
            let req: Value = serde_json::from_slice(&req_bytes).expect("req");
            let status_rec = json!({
                "op": OP_REQUEST_RESPONSE,
                "d": {
                    "requestType": "GetRecordStatus",
                    "requestId": req["d"]["requestId"],
                    "requestStatus": { "result": true, "code": 100 },
                    "responseData": {
                        "outputActive": true,
                        "outputPaused": false,
                        "outputDuration": 8000
                    }
                }
            })
            .to_string();
            sock.write_all(&encode_server_frame(true, 0x1, status_rec.as_bytes()))
                .expect("write status_rec");

            // Recibe ToggleRecordPause y lo rechaza (ej. salida sin soporte de pausa)
            let (_, pause_bytes) = read_client_frame(&mut sock);
            let pause_req: Value = serde_json::from_slice(&pause_bytes).expect("pause req");
            assert_eq!(pause_req["d"]["requestType"], "ToggleRecordPause");
            let pause_err = json!({
                "op": OP_REQUEST_RESPONSE,
                "d": {
                    "requestType": "ToggleRecordPause",
                    "requestId": pause_req["d"]["requestId"],
                    "requestStatus": {
                        "result": false,
                        "code": 502,
                        "comment": "Output cannot be paused"
                    }
                }
            })
            .to_string();
            sock.write_all(&encode_server_frame(true, 0x1, pause_err.as_bytes()))
                .expect("write pause_err");

            // Debe revalidar con GetRecordStatus para mantener coherencia
            let (_, resync_bytes) = read_client_frame(&mut sock);
            let resync_req: Value = serde_json::from_slice(&resync_bytes).expect("resync req");
            assert_eq!(resync_req["d"]["requestType"], "GetRecordStatus");
            let resync_resp = json!({
                "op": OP_REQUEST_RESPONSE,
                "d": {
                    "requestType": "GetRecordStatus",
                    "requestId": resync_req["d"]["requestId"],
                    "requestStatus": { "result": true, "code": 100 },
                    "responseData": {
                        "outputActive": true,
                        "outputPaused": false,
                        "outputDuration": 9000
                    }
                }
            })
            .to_string();
            sock.write_all(&encode_server_frame(true, 0x1, resync_resp.as_bytes()))
                .expect("write resync_resp");

            // Siguiente acción exitosa (StopRecord) debe limpiar lastError y revalidar estado
            let (_, stop_bytes) = read_client_frame(&mut sock);
            let stop_req: Value = serde_json::from_slice(&stop_bytes).expect("stop req");
            assert_eq!(stop_req["d"]["requestType"], "StopRecord");
            let stop_ok = json!({
                "op": OP_REQUEST_RESPONSE,
                "d": {
                    "requestType": "StopRecord",
                    "requestId": stop_req["d"]["requestId"],
                    "requestStatus": { "result": true, "code": 100 },
                    "responseData": { "outputPath": "/tmp/out.mkv" }
                }
            })
            .to_string();
            sock.write_all(&encode_server_frame(true, 0x1, stop_ok.as_bytes()))
                .expect("write stop_ok");

            let (_, final_bytes) = read_client_frame(&mut sock);
            let final_req: Value = serde_json::from_slice(&final_bytes).expect("final req");
            assert_eq!(final_req["d"]["requestType"], "GetRecordStatus");
            let final_resp = json!({
                "op": OP_REQUEST_RESPONSE,
                "d": {
                    "requestType": "GetRecordStatus",
                    "requestId": final_req["d"]["requestId"],
                    "requestStatus": { "result": true, "code": 100 },
                    "responseData": {
                        "outputActive": false,
                        "outputPaused": false,
                        "outputDuration": 0
                    }
                }
            })
            .to_string();
            sock.write_all(&encode_server_frame(true, 0x1, final_resp.as_bytes()))
                .expect("write final_resp");
        });

        let handle = ObsHandle::new().expect("obs handle");
        handle.update_config(ObsConfig {
            host: "127.0.0.1".to_string(),
            port,
            password: String::new(),
            enabled: true,
        });

        let closing = Arc::new(AtomicBool::new(false));
        let sent_pause = Arc::new(AtomicBool::new(false));
        let sent_stop = Arc::new(AtomicBool::new(false));
        let emitted: Arc<Mutex<Vec<Value>>> = Arc::new(Mutex::new(Vec::new()));

        let closing_check = Arc::clone(&closing);
        let closing_emit = Arc::clone(&closing);
        let sent_pause_c = Arc::clone(&sent_pause);
        let sent_stop_c = Arc::clone(&sent_stop);
        let emitted_c = Arc::clone(&emitted);
        let handle_c = handle.clone();

        future::block_on(obs_loop(
            handle_c,
            || closing_check.load(Ordering::Acquire),
            move |val| {
                emitted_c.lock().expect("lock").push(val.clone());
                if val["recording"] == true
                    && !sent_pause_c.swap(true, Ordering::SeqCst)
                {
                    handle.toggle_pause();
                } else if val["lastError"] == "Pausa: Output cannot be paused"
                    && val["recordTimeMs"] == 9000
                    && !sent_stop_c.swap(true, Ordering::SeqCst)
                {
                    handle.stop_record();
                } else if sent_stop_c.load(Ordering::SeqCst)
                    && val["recording"] == false
                    && val["lastError"] == ""
                {
                    closing_emit.store(true, Ordering::Release);
                }
            },
        ));

        server.join().expect("server thread");

        let events = emitted.lock().expect("events").clone();
        assert!(
            events.iter().any(|e| {
                e["lastError"] == "Pausa: Output cannot be paused"
                    && e["recording"] == true
                    && e["paused"] == false
                    && e["recordTimeMs"] == 9000
            }),
            "lastError debe persistir tras el GetRecordStatus de revalidación: {events:?}"
        );
        let last = events.last().expect("last");
        assert_eq!(last["recording"], false);
        assert_eq!(last["lastError"], "");
    }
}
