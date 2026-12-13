namespace net_unix;
import std;
import net;
struct Channel { fd: i64 = -1, eof: bool = false, sent_end: bool = false }
fn unix_diagnostic(rc: i64) -> const u8[:] {
    if rc == 0 { return "ok"; } if rc == 1 { return "expected absolute Unix socket path"; }
    if rc == 2 { return "invalid component or ambiguous URI"; } if rc == 3 { return "socket path exceeds 103 bytes"; }
    if rc == 4 { return "channel unavailable"; } if rc == 5 { return "invalid timeout or read size"; }
    if rc == 6 { return "connect failed"; } if rc == 7 { return "read timed out"; } if rc == 8 { return "peer closed write side"; }
    return "socket I/O failed";
}
// Bind the caller's address buffer to a canonical filesystem endpoint.
// Never unlink a filesystem object or resolve symlinks.
fn bind_path(raw: const u8[:], out: u8[>..]&) -> i64 {
    if raw.len > 4096 { return 3; }
    let uri = raw.len >= 7 && raw[0..7] == "unix://";
    let base = if uri { 7 } else { 0 };
    if raw.len <= base || raw[base] != 47 || raw[raw.len - 1] == 47 { return 1; }
    var path = str(""); var i = base;
    while i < raw.len {
        if raw[i] == 47 { i += 1; continue; }
        let start = i;
        while i < raw.len && raw[i] != 47 {
            let c = raw[i]; if c < 32 || c == 127 || (uri && (c == 35 || c == 63 || c == 37)) { return 2; } i += 1;
        }
        let part = raw[start..i];
        if part[..] == "." || part[..] == ".." { return 2; }
        path.push(47); path.append(part);
        if path.len > 103 { return 3; }
    }
    if path.len == 0 { return 1; }
    out.clear(); out.append(path); return 0;
}
// On success the caller relinquishes fd. A failed adoption leaves ownership unchanged.
fn adopt(c: Channel&, fd: i64&, ms: i64) -> i64 {
    if c.fd > 0 || fd <= 0 { return 4; } if ms < 1 || ms > 60000 { return 5; }
    if !net::set_timeout(fd, ms as i32, ms as i32) { return 9; }
    c = Channel { fd, false, false }; fd = -1; return 0;
}
// ms governs established I/O only. POSIX connect_unix is synchronous.
fn connect_path(c: Channel&, raw: const u8[:], ms: i64) -> i64 {
    if c.fd > 0 { return 4; } if ms < 1 || ms > 60000 { return 5; }
    var path = str(""); let rc = bind_path(raw, path); if rc != 0 { return rc; }
    var fd = net::connect_unix(path); if fd <= 0 { return 6; }
    let result = adopt(c, fd, ms); if result != 0 { net::close(fd); } return result;
}
fn take(c: Channel&) -> i64 { let fd = c.fd; c = Channel { .. }; return fd; }
fn close(c: Channel&) { let fd = take(c); if fd > 0 { net::close(fd); } }
fn read_chunk(c: Channel&, max: i64, out: u8[>..]&) -> i64 {
    if c.fd <= 0 { return 4; } if c.eof { return 8; } if max < 1 || max > 1048576 { return 5; }
    var buf = str(""); let n = net::read(c.fd, buf, max);
    if n == 0 { c.eof = true; return 8; } if n == -2 { return 7; } if n < 0 { return 9; }
    out.append(buf); return 0;
}
fn write_chunk(c: Channel&, data: const u8[:], sent: i64&) -> i64 {
    if c.fd <= 0 || c.sent_end { return 4; }
    let n = net::write(c.fd, data); sent = if n < 0 { 0 } else { n };
    if n != data.len { return 9; } return 0;
}
fn shutdown_write(c: Channel&) -> i64 {
    if c.fd <= 0 || c.sent_end { return 4; }
    if !net::shutdown_write(c.fd) { return 9; } c.sent_end = true; return 0;
}

// Systemd sd_notify, WATCHDOG_USEC/PID, and LISTEN_FDS/PID protocol (coreos/go-systemd/v22).
// Returns: 0=disabled (empty), 1=ok (resolved into out), <0=error (out untouched).
fn sd_notify_socket(raw: const u8[:], out: u8[>..]&, is_abstract: bool&) -> i64 {
    if raw.len == 0 { is_abstract = false; return 0; }
    if raw[0] == '@' {
        if raw.len < 2 || raw.len > 103 { return -3; }
        for c in raw[1..] { if c < 32 || c == 127 { return -2; } }
        out.clear(); out.append(raw); is_abstract = true;
        return 1;
    }
    if raw[0] != '/' { return -1; }
    var norm = str("");
    let rc = bind_path(raw, norm);
    if rc != 0 { return -rc; }
    out.clear(); out.append(norm); is_abstract = false;
    return 1;
}
fn sd_notify_encode(
    ready:  bool, reloading: bool, stopping: bool, watchdog: bool,
    status: const u8[:], extend_usec: i64, out: u8[>..]&,
) -> bool {
    if out.len != 0 || extend_usec < 0 || status.len > 256 { return false; }
    if (ready && stopping) || (reloading && stopping) { return false; }
    for c in status { if c == '\n' || c == '\r' || c == 0 { return false; } }
    if !ready && !reloading && !stopping && !watchdog && status.len == 0 && extend_usec == 0 { return false; }
    var buf = str("");
    if ready { buf.append("READY=1\n"); }
    if reloading { buf.append("RELOADING=1\n"); }
    if stopping { buf.append("STOPPING=1\n"); }
    if watchdog { buf.append("WATCHDOG=1\n"); }
    if extend_usec > 0 { buf.append("EXTEND_TIMEOUT_USEC="); format(buf, extend_usec); buf.push('\n'); }
    if status.len > 0 { buf.append("STATUS="); buf.append(status); buf.push('\n'); }
    out.append(buf);
    return true;
}
// Transport over POSIX Unix stream socket (K stdlib lacks SOCK_DGRAM Unix datagrams).
fn sd_notify_send_stream(raw_socket: const u8[:], payload: const u8[:], ms: i64) -> i64 {
    if payload.len == 0 || payload.len > 4096 || ms < 1 || ms > 60000 { return 5; }
    var path = str(""); var abs = false;
    let sr = sd_notify_socket(raw_socket, path, abs);
    if sr == 0 { return 0; }
    if sr < 0 || abs { return 1; }
    var ch = Channel { .. };
    let rc = connect_path(ch, path, ms);
    if rc != 0 { return rc; }
    defer close(ch);
    var sent: i64 = 0;
    let wrc = write_chunk(ch, payload, sent);
    if wrc != 0 { return wrc; }
    let _ = shutdown_write(ch);
    return 0;
}
// Returns: 0=disabled or PID mismatch, >0=watchdog interval in ms, -1=malformed.
fn sd_watchdog_interval_ms(watchdog_usec: const u8[:], watchdog_pid: const u8[:], current_pid: i64) -> i64 {
    if current_pid <= 0 { return -1; }
    if watchdog_usec.len == 0 { return 0; }
    if watchdog_pid.len > 0 {
        let wpid, ok = parse_int(watchdog_pid);
        if !ok || wpid <= 0 { return -1; }
        if wpid != current_pid { return 0; }
    }
    let usec, ok = parse_int(watchdog_usec);
    if !ok || usec <= 0 { return -1; }
    let ms = usec / 1000;
    return if ms == 0 { 1 } else { ms };
}
// Returns: 0=not for this PID or disabled, >0=inherited FD count starting at FD 3, -1=malformed.
fn sd_listen_fds(listen_pid: const u8[:], listen_fds: const u8[:], current_pid: i64) -> i64 {
    if current_pid <= 0 { return -1; }
    if listen_pid.len == 0 { return 0; }
    let lpid, ok = parse_int(listen_pid);
    if !ok || lpid <= 0 { return -1; }
    if lpid != current_pid { return 0; }
    if listen_fds.len == 0 { return 0; }
    let n, nok = parse_int(listen_fds);
    if !nok || n < 0 || n > 1024 { return -1; }
    return n;
}
