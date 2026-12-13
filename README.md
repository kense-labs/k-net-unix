# k-net-unix

K0407 · 本地套接字 · **实验性实现** · [MIT](LICENSE) · [生态目录](https://github.com/kense-labs/kense/tree/main/ecosystem)

bind_path 将绝对路径或 unix:/// 地址规范化到调用方缓冲区，限 103 字节。connect_path 同步连接 Unix 套接字，支持显式接管、移交、半关闭、短读和超时诊断。新增面向 coreos/go-systemd/v22 的 NOTIFY_SOCKET 解析（绝对与抽象路径）、sd_notify KEY=VALUE 编码与防换行注入校验、WATCHDOG_USEC/PID 解析、LISTEN_FDS/PID 校验与 Unix 流套接字投递。K 标准库暂未暴露 SOCK_DGRAM Unix 数据报或 systemd 进程环境擦除。

## 使用与验证

在消费项目运行 `k add kense-labs/k-net-unix` 和 `k lock`，然后在源码中使用 `import net_unix;`。

[实现](net_unix.k) · [端到端示例](tests/e2e.k) · [验证记录与反例](verification/README.md)

~~~sh
k install --locked --offline
k test --locked --offline
k verify
k build --locked --offline
~~~

保留原 668 项地址规范化与通道状态判据，新增 16 项 NOTIFY_SOCKET 判据、64 项 sd_notify 编码与防注入判据、24 项 Watchdog PID/间隔判据与 24 项 LISTEN_FDS/PID 判据，共 796 项。真实 Unix 套接字通知收发由独立联测覆盖。

[设计](DESIGN.md)、[接口草案](API.md)和[验收规划](ACCEPTANCE.md)保留立项时的约定。已验证边界以当前证据为准。
