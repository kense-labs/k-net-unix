# 有限域契约验证

- 实现提交 `9d0149d132b3c74acea61a68fde4c8743d9f2d72`，工具 `k v0.4.1-65-gaa152f5 (runtime ad0b647c1a57)`
- [端到端程序](../tests/e2e.k) 通过。验证范围为bind_path 将绝对路径或 unix:/// 地址规范化到调用方缓冲区，限 103 字节。connect_path 同步连接 Unix 套接字，支持显式接管、移交、半关闭、短读和超时诊断。新增面向 coreos/go-systemd/v22 的 NOTIFY_SOCKET 解析（绝对与抽象路径）、sd_notify KEY=VALUE 编码与防换行注入校验、WATCHDOG_USEC/PID 解析、LISTEN_FDS/PID 校验与 Unix 流套接字投递。K 标准库暂未暴露 SOCK_DGRAM Unix 数据报或 systemd 进程环境擦除。
- [独立判据及枚举](model.k) 生成 796 个观察值，期望为真的有 394 个，为假的有 402 个。
- 输入边界为保留原 668 项地址规范化与通道状态判据，新增 16 项 NOTIFY_SOCKET 判据、64 项 sd_notify 编码与防注入判据、24 项 Watchdog PID/间隔判据与 24 项 LISTEN_FDS/PID 判据，共 796 项。真实 Unix 套接字通知收发由独立联测覆盖。
- 契约文件 SHA-256 为 `5a555e06f1090d69d4a83d937251d6652857f84a13c4fb512ecb359b996233c7`。

## 结果

```text
states: 1591 generated, 796 distinct, 0 left on queue, depth 2
actions (times enabled): Done=795 Evaluate=795
VERDICT: PASS
states: 1593 generated, 797 distinct, 0 left on queue, depth 2
actions (times enabled): Done=796 Evaluate=796
VERDICT: PASS
```

TLC 穷举前 N−1 和全部 N 个观察值。每个编号由 K 测试程序的循环确定。每行包含编号、独立预期、实际判定与后置条件。模型校验判定相符且后置条件成立。检查对象是实际 K 代码在有限域内的结果表，不覆盖未枚举输入、真实并发交错、编译器正确性或外部服务行为。

## 反例

在临时副本把 `    for c in status { if c == '\n' || c == '\r' || c == 0 { return false; } }` 改为 `    for c in status { if c == 0 { return false; } }` 后，第 686 号观察值出现反例。预期 0，实际 1，后置条件 0。模型中反转 Observed 判断也触发 ContractHolds 违规。原始源码未被更改。

## 复核

运行 `k run tests/e2e.k` 和 `k run verification/model.k`。正式复核使用 kense 主仓库的 [验证脚本](https://github.com/kense-labs/kense/blob/main/ecosystem/verify.py) 和 dmoka/skills 的 model-check-design 工具。
