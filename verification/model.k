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
}
