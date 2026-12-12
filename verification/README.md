# 有限域契约验证

- 实现提交 `4a44bf26b1a3429ae01c5554cd643b2575506251`，工具 `k v0.4.1-65-gaa152f5 (runtime ad0b647c1a57)`
- [端到端程序](../tests/e2e.k) 通过。验证范围为bind_path 将绝对路径或 unix:/// 地址规范化到调用方缓冲区，限 103 字节。connect_path 同步连接 Unix 套接字，支持显式接管、移交、半关闭、短读和超时诊断。Channel 须单一持有，使用后 close 或 take。标准库没有 Unix 服务端监听，超时仅用于连接后的读写，无法约束建连时间。
- [独立判据及枚举](model.k) 生成 668 个观察值，期望为真的有 334 个，为假的有 334 个。
- 输入边界为六类地址与 0–105 字节文件名，检查错误时保持原值和输入不变。另检查 32 种通道状态的重复接管拒绝与单次移交。TCP 回环验证超时、半关闭、单字节读取和重复关闭。可用 tests/e2e.k 的 --echo 参数指定已有 Unix 回显套接字，该对端需读到半关闭后原样回写并关闭。网络时序不在模型内。
- 契约文件 SHA-256 为 `ba70b9991f91aaf3e4d730f1ebe6a5a517850586f8cea2255df71ec53c4d6819`。

## 结果

```text
states: 1335 generated, 668 distinct, 0 left on queue, depth 2
actions (times enabled): Done=667 Evaluate=667
VERDICT: PASS
states: 1337 generated, 669 distinct, 0 left on queue, depth 2
actions (times enabled): Done=668 Evaluate=668
VERDICT: PASS
```

TLC 穷举前 N−1 和全部 N 个观察值。每个编号由 K 测试程序的循环确定。每行包含编号、独立预期、实际判定与后置条件。模型校验判定相符且后置条件成立。检查对象是实际 K 代码在有限域内的结果表，不覆盖未枚举输入、真实并发交错、编译器正确性或外部服务行为。

## 反例

在临时副本把 `path.len > 103` 改为 `path.len >= 103` 后，第 592 号观察值出现反例。预期 1，实际 0，后置条件 0。模型中反转 Observed 判断也触发 ContractHolds 违规。原始源码未被更改。

## 复核

运行 `k run tests/e2e.k` 和 `k run verification/model.k`。正式复核使用 kense 主仓库的 [验证脚本](https://github.com/kense-labs/kense/blob/main/ecosystem/verify.py) 和 dmoka/skills 的 model-check-design 工具。
