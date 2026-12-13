# 本地套接字接口草案

建议导入名为 `net_unix`。以下为讨论用伪签名，未承诺 K ABI。

```text
bind_path(input, options) -> Result
unix_diagnostic(error) -> Diagnostic
```

| 契约 | 含义 |
| --- | --- |
| 输入 | 地址或网络事件，首个夹具使用「为本地套接字构造最小有效地址或网络事件，调用 bind_path。对照组覆盖回环端点、IPv6 和断开事件」 |
| 成功 | 返回规范地址或连接状态，可按[验收用例](ACCEPTANCE.md)复核 |
| 失败 | 保留错误分类和出错上下文。非法地址和超时不得无限等待 |
| 生命周期 | 调用方持有输入。跨调用保存的数据须显式复制或转移所有权 |

## Systemd 通知与激活协议（github.com/coreos/go-systemd/v22）

- `sd_notify_socket(raw, out, is_abstract)`：解析 `NOTIFY_SOCKET`（空串返回 0 表示未启用；`/` 开头走 `bind_path`；`@` 开头支持 Linux 抽象命名空间，拒绝控制字符与超长路径）。
- `sd_notify_encode(ready, reloading, stopping, watchdog, status, extend_usec, out)`：编码 `READY=1`/`RELOADING=1`/`STOPPING=1`/`WATCHDOG=1`/`EXTEND_TIMEOUT_USEC=...`/`STATUS=...` 通知正文；拒绝冲突生命周期标志（如同时 `ready` 与 `stopping`）及含 `\n`/`\r`/`\0` 的 `STATUS` 以防字段注入。
- `sd_notify_send_stream(socket_path, payload, ms)`：通过 Unix 域流套接字发送通知正文（标准 `sd_notify` 使用 `SOCK_DGRAM`，K 标准库尚未暴露 Unix 数据报原语，此处提供协议编码与流式传输子集）。
- `sd_watchdog_interval_ms(watchdog_usec, watchdog_pid, current_pid)` 与 `sd_listen_fds(listen_pid, listen_fds, current_pid)`：按 `go-systemd/v22` 规则校验 `WATCHDOG_PID`/`LISTEN_PID` 与当前进程 PID 绑定，并解析看门狗间隔与继承描述符数量。
