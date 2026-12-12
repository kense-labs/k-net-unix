import std;
import net_unix from "..";
import net;
import os;
fn exchange(c: net_unix::Channel&, peer: i64) {
    var out = str("x"); var n = 0;
    assert(net_unix::read_chunk(c, 0, out) == 5);
    if peer > 0 { assert(net_unix::read_chunk(c, 1, out) == 7 && out[..] == "x"); }
    assert(net_unix::write_chunk(c, "hi", n) == 0 && n == 2);
    assert(net_unix::shutdown_write(c) == 0 && net_unix::write_chunk(c, "!", n) == 4);
    if peer > 0 {
        var data = str(""); assert(net::set_timeout(peer, 1000, 1000));
        while data.len < 2 { assert(net::read(peer, data, 2) > 0); }
        assert(data[..] == "hi" && net::read(peer, data, 1) == 0 && net::write(peer, data) == 2 && net::shutdown_write(peer));
    }
    for j in 2 { assert(net_unix::read_chunk(c, 1, out) == 0); }
    assert(out[..] == "xhi" && net_unix::read_chunk(c, 1, out) == 8 && net_unix::read_chunk(c, 1, out) == 8);
    net_unix::close(c); net_unix::close(c); assert(net_unix::take(c) == -1);
}
fn main() {
    var path = str("old"); assert(net_unix::bind_path("unix:///run//k3s/containerd/containerd.sock", path) == 0);
    assert(path[..] == "/run/k3s/containerd/containerd.sock");
    assert(net_unix::bind_path("[::1]:80", path) == 1 && net_unix::bind_path("/a\0b", path) == 2 && path[..] == "/run/k3s/containerd/containerd.sock");
    var c = net_unix::Channel { .. };
    assert(net_unix::connect_path(c, "/dev/null/unavailable", 50) == 6 && c.fd < 0);
    let l = net::listen_tcp("127.0.0.1", 0); assert(l > 0); defer net::close(l);
    for j in 2 {
        var fd = net::connect_tcp("127.0.0.1", net::local_port(l), 1000); assert(fd > 0);
        let peer = net::accept(l, 1000); assert(peer > 0); defer net::close(peer);
        assert(net_unix::adopt(c, fd, 0) == 5 && fd > 0);
        assert(net_unix::adopt(c, fd, 50) == 0 && fd < 0);
        assert(net_unix::connect_path(c, "/unused", 100) == 4);
        exchange(c, peer);
    }
    let av = args(); if av.len == 3 && av[1] == "--echo" { assert(net_unix::connect_path(c, av[2], 1000) == 0); exchange(c, 0); }
    print("E2E OK");
}
