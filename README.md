# k-net-unix

K0407 · 本地套接字 · **实验性实现** · [MIT](LICENSE) · [生态目录](https://github.com/kense-labs/kense/tree/main/ecosystem)

bind_path 将绝对路径或 unix:/// 地址规范化到调用方缓冲区，限 103 字节。connect_path 同步连接 Unix 套接字，支持显式接管、移交、半关闭、短读和超时诊断。Channel 须单一持有，使用后 close 或 take。标准库没有 Unix 服务端监听，超时仅用于连接后的读写，无法约束建连时间。

## 使用与验证

在消费项目运行 `k add kense-labs/k-net-unix` 和 `k lock`，然后在源码中使用 `import net_unix;`。

[实现](net_unix.k) · [端到端示例](tests/e2e.k) · [验证记录与反例](verification/README.md)

~~~sh
k install --locked --offline
k test --locked --offline
k verify
k build --locked --offline
~~~

六类地址与 0–105 字节文件名，检查错误时保持原值和输入不变。另检查 32 种通道状态的重复接管拒绝与单次移交。TCP 回环验证超时、半关闭、单字节读取和重复关闭。可用 tests/e2e.k 的 --echo 参数指定已有 Unix 回显套接字，该对端需读到半关闭后原样回写并关闭。网络时序不在模型内。

[设计](DESIGN.md)、[接口草案](API.md)和[验收规划](ACCEPTANCE.md)保留立项时的约定。已验证边界以当前证据为准。
