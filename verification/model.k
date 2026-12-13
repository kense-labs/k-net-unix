import std;
import net_unix from "..";
fn law(index: i64, expected: bool, actual: bool, post: bool) {
    print(index, " ", if expected { 1 } else { 0 }, " ", if actual { 1 } else { 0 }, " ", if post { 1 } else { 0 });
}
fn main() {
    var n = 0;
    for count in 106 { for mode in 6 {
        var leaf = str(""); for i in count { leaf.push(97); }
        var src = str("/");
        if mode == 1 { src = str("unix:///"); } if mode == 2 { src = str("/../"); } if mode == 3 { src = str("unix://host/"); } if mode == 4 { src = str("/run///"); } if mode == 5 { src = str("unix:///%"); }
        src.append(leaf);
        let original = str(src); var output = str("old"); let rc = net_unix::bind_path(src, output);
        let want = count > 0 && (((mode == 0 || mode == 1) && count <= 102) || (mode == 4 && count <= 98));
        var expected = str("old"); if want { expected = str("/"); if mode == 4 { expected.append("run/"); } expected.append(leaf); }
        law(n, want, rc == 0, output[..] == expected[..] && src[..] == original[..]); n += 1;
    } }

    for id in 8 { for eof in 2 { for sent in 2 {
        var c = net_unix::Channel { id + 1, eof == 1, sent == 1 }; var incoming = id + 100;
        let refused = net_unix::adopt(c, incoming, 100);
        let unchanged = c.fd == id + 1 && incoming == id + 100 && c.eof == (eof == 1) && c.sent_end == (sent == 1);
        let first = net_unix::take(c); let second = net_unix::take(c);
        law(n, true, refused == 4 && first == id + 1 && second < 0, unchanged && !c.eof && !c.sent_end && c.fd < 0); n += 1;
    } } }

    // 668..683 (16): sd_notify_socket parsing (empty, filesystem, abstract, invalid).
    let nsocks = [
        "", "/run/systemd/notify", "/run//systemd/notify", "@/org/freedesktop/systemd1/notify",
        "@notify", "relative/sock", "unix:///run/notify", "@",
        "/../etc/notify", "/a\x01b", "@a\x01b", "/run/notify/",
        "/tmp/k3s.sock", "@k3s-notify", "http://x", "/a",
    ];
    let nrc = [0, 1, 1, 1, 1, -1, -1, -3, -2, -2, -2, -1, 1, 1, -1, 1];
    for i in 16 {
        var out = str("keep"); var abs = true;
        let rc = net_unix::sd_notify_socket(nsocks[i], out, abs);
        let want_abs = nsocks[i].len > 1 && nsocks[i][0] == '@' && nrc[i] == 1;
        let post = if nrc[i] == 1 { abs == want_abs && out.len > 0 } else { out[..] == "keep" };
        law(n, nrc[i] >= 0, rc == nrc[i] && rc >= 0, post); n += 1;
    }

    // 684..747 (64): sd_notify_encode across flags, extend_usec, and status injection checks.
    let statuses = ["", "k3s ready", "bad\nSTOPPING=1", "bad\rline"];
    for ri in 2 { for si in 2 { for wi in 2 { for ei in 2 { for sti in 4 {
        let ready = ri == 1; let stop = si == 1; let wd = wi == 1;
        let ext: i64 = if ei == 1 { 5000000 } else { 0 };
        var out = str("");
        let ok = net_unix::sd_notify_encode(ready, false, stop, wd, statuses[sti], ext, out);
        let conflict = ready && stop;
        let bad_st = sti >= 2;
        let empty_all = !ready && !stop && !wd && ext == 0 && sti == 0;
        let want = !conflict && !bad_st && !empty_all;
        let post = if want {
            (find(out, "READY=1\n") >= 0) == ready
                && (find(out, "STOPPING=1\n") >= 0) == stop
                && (find(out, "WATCHDOG=1\n") >= 0) == wd
                && (find(out, "EXTEND_TIMEOUT_USEC=5000000\n") >= 0) == (ei == 1)
                && (find(out, "STATUS=k3s ready\n") >= 0) == (sti == 1)
        } else { out.len == 0 };
        law(n, want, ok, post); n += 1;
    } } } } }

    // 748..771 (24): sd_watchdog_interval_ms across usec x pid binding.
    let w_usecs = ["", "30000000", "500", "0", "-10", "abc"];
    let w_pids = ["", "42", "99", "bad"];
    for ui in 6 { for pi in 4 {
        let got = net_unix::sd_watchdog_interval_ms(w_usecs[ui], w_pids[pi], 42);
        var want: i64 = 0;
        if ui == 0 { want = 0; }
        else if pi == 3 { want = -1; }
        else if pi == 2 { want = 0; }
        else if ui >= 3 { want = -1; }
        else if ui == 1 { want = 30000; }
        else { want = 1; }
        law(n, want >= 0, got == want && got >= 0, got == want); n += 1;
    } }

    // 772..795 (24): sd_listen_fds across pid x fd count.
    let l_pids = ["", "42", "99", "bad"];
    let l_fds = ["", "0", "3", "1024", "1025", "-1"];
    for pi in 4 { for fi in 6 {
        let got = net_unix::sd_listen_fds(l_pids[pi], l_fds[fi], 42);
        var want: i64 = 0;
        if pi == 0 || pi == 2 { want = 0; }
        else if pi == 3 { want = -1; }
        else if fi == 0 || fi == 1 { want = 0; }
        else if fi == 2 { want = 3; }
        else if fi == 3 { want = 1024; }
        else { want = -1; }
        law(n, want >= 0, got == want && got >= 0, got == want); n += 1;
    } }
}
