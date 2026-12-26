# 第十七天学习日志

日期：12/26

## 今天的目标

- 定向补洞与覆盖率闭环
- 通过项目外修改DUT逻辑实现人为故障注入
## 实际完成的操作
- 在D31生成的覆盖率报告基础上改进测试用例

- 六个测试结果
    | 测试 | 原版 | 缺陷A 仅支持同拍保存 | 缺陷B 忽略字节使能 |
    |---|---|---|---|
    | A 地址先到两拍、全字写 | PASS | FAIL-TIMEOUT | PASS |
    | B 地址数据同拍、部分写后读回 | PASS | PASS | SB_RDATA_FAIL |
- 故障 C：R 通道背压期间数据发生变化
- 故障 D：FLAGS 写 1 清位变成写 1 置位
- | DUT 版本 | 测试 C：R 背压两拍 | 测试 D：wstrb0001写FLAGS |
    |---|---|---|
    | 正常 DUT | ✅ PASS | ✅ PASS |
    | 缺陷 C | 🔴 R_HOLD_FAIL | ✅ PASS |
    | 缺陷 C且关闭保持检查 | ✅ PASS | ✅ PASS |
    | 缺陷 D | ✅ PASS | 🔴 SB_RDATA_FAIL |
## 今天理解的概念


- Coverage Closure覆盖率闭环
     制定验证计划
           ↓
       编写测试
           ↓
       运行仿真
           ↓
    统计功能覆盖率 ← D31
           ↓
     分析覆盖缺口  ← D32
           ↓
     编写定向测试
           ↓
     重新运行仿真
           ↓
     确认缺口关闭
- Traceability验证可追溯性
    每一条需求都能找到对应的设计、实现和测试证据，并能反向追查来源
- 具体验证闭环：
  
| 计划 | 定向用例 | 覆盖证据 | 行为证据 |
|---|---|---|---|
| T16 只收到 W 时复位 | test_d32_w_reset → test_reset_half(0) | D27_HALF_SETUP AW=0 W=1，D32_T16_PASS before=0 after=1，47 RESET_W_ONLY hits=1 | D27_W_ONLY_PASS，复位后新数据到达前无提前 B 响应，CTRL 读回 CAFEBABE，SCRATCH 读回 00000000

- 如果某个覆盖项始终没有命中，是否一定需要继续增加测试用例？

    >例如，你的 ID 寄存器是只读的，那么有没有必要要求它覆盖 16 种 WSTRB 下的成功写入？
    ——对于只读 ID 寄存器：0～15 任意 WSTRB 的“成功写入”在当前规格中都是非法场景，不应该存在成功写入语义；这种要求与spec矛盾，没有增加测试用例的价值。
- **假设功能覆盖率已经达到 100%，为什么仍然有必要进行故障注入？**
  覆盖率主要说明测试执行到了哪些场景或覆盖点，不直接证明检查器能识别错误。故障注入是在验证测试本身,两者结合，才能更有把握地说明验证闭环不仅覆盖了场景，也确实能检测对应缺陷。
- W1C和W1S的写法区别：
  flags_q <= flags_q & ~wdata_q;
  flags_q <= flags_q | wdata_q;
- 如果 Reference Model 和 DUT 恰好犯了相同的逻辑错误，Scoreboard 还能发现吗？
  如果 Reference Model 和 DUT 对同一场景犯了相同错误，Scoreboard 很可能发现不了
## 需要掌握知识
| 编号 | 注入缺陷 | 检测机制 |
|---|---|---|
| A | AW/W 必须同拍 | Driver 超时保护 |
| B | 忽略 WSTRB | Reference Model + Scoreboard |
| C | R 背压期间数据变化 | 协议稳定性检查器 |
| D | W1C 错误实现为 W1S | Reference Model + Scoreboard |
## 遇到的问题
`$fdisplay`是对文件内容的写入而`$display`是把汇总文字输出到仿真终端

$fdisplay(fd, ...)：输出内容后自动换行，类似 $display。
$fwrite(fd, ...)：输出后不自动换行，类似 $write；需要时在格式字符串里加 \n。
| 故障 | 最小触发条件 | 检测模块 | 首条错误 |
|---|---|---|---|
| AW/W 必须同拍 | AW、W 分拍握手 | Driver | DRV_B_TIMEOUT |
| 忽略 WSTRB | 部分写入后读回 | Scoreboard | SB_RDATA_FAIL |

手动把测试用tb中用例B中strb0101改为1111，重跑后D33_B_PASS,从而D33_MATRIX_FAIL
## 下一步

