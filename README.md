# AXI4-Lite 数字 IC 验证学习项目

这个仓库记录我从基础 Verilog/SystemVerilog 实验，逐步搭建 AXI4-Lite 寄存器外设自检验证平台的学习过程。

用 SystemVerilog 实现了一个 32 位 AXI4-Lite 寄存器外设和自检验证环境。当前 `tb_top` 覆盖定向读写、随机背压、同地址并发读写与事务中途复位。

[外设规格](docs/spec_v1.md) · [测试计划](docs/test_plan.md) · [第四周回归报告](results/week4_regression.md) · [D28 多种子复现实验](docs/d28_regression.md)

## 当前进度

| 阶段 | 已有成果 | 状态 |
|---|---|---|
| D1 环境搭建 | Hello 仿真、基础 SystemVerilog 功能探测 | 工具记录中 Vivado T0/T1 通过 |
| D2 组合逻辑与位宽 | HDLBits 练习、32 位字节选择器及 TB | 已有代码，选择器 TB 目前打印结果，尚未自动比较 |
| D3 时序与复位 | 带使能和同步复位的 8 位计数器 | 已实现 |
| D4 自动检查 | 计数器自检、错误报告、超时保护 | 已通过仿真和人为错误检测实验 |
| D5 工程整理 | Hello 和计数器运行脚本、Git 版本记录 | 已建立 |
| D6 至 D8 协议与规格 | 五通道学习、读写时序图、寄存器规格与测试计划 | 已建立 |
| D9 复位 | 外设端口、异步低有效复位、复位值检查 | 已有自检与通过记录 |
| D10 读通道 | 寄存器读回、非法地址读响应、R 背压保持 | 已有自检与通过记录 |
| D11 至 D12 写通道 | AW/W 独立接收、三种到达顺序、B 背压、写后读回、连续写 | 已有自检与通过记录 |
| D13 至 D14 寄存器语义与整理 | WSTRB、FLAGS W1C、ID 写保护、错误写后合法写的回归、文档整理 | 当前保留的定向用例通过，覆盖范围见下文 |
| D15 至 D16 | AW/W 独立发送延迟、握手超时、可变复位时长与复位后读写 | 定向测试通过 |
| D17 | 被动 Monitor 记录五通道握手、载荷与次数 | 计数检查通过 |
| D18 至 D19 | 独立参考模型预测读写结果，Scoreboard 比对 B/R 响应 | 通过，曾用错误 ID 期望值验证检错能力 |
| D20 | 新的读写 Driver 无需手填期望值 | 7 写、9 读通过 |
| D21 | 将定向测试封装为 task，提取事务计数与未完成事务检查 | 11 组回归通过 |
| D22～D23 | 固定种子随机写读、AW/W 独立延迟、B/R 背压与稳定性检查 | 3 轮数据测试和 1 轮时序测试通过 |
| D24～D25 | SCRATCH 字节使能覆盖、两个 RW 地址与 WSTRB 交叉覆盖 | 16/16 和 32/32 |
| D26 | 比较写提交前、同拍、后一拍的读快照 | 旧值、旧值、新值，3 组通过 |
| D27 | 仅 AW、仅 W、B 背压、R 背压时复位 | 4 组均恢复正常读写 |
| D28 | 周回归、错误写隔离与 10 个种子的扩展实验 | 扩展用例在独立副本中通过，见回归报告 |

## 工具环境

- 操作系统：Windows。
- 编辑器：VS Code，日常使用为调用 XSIM 的仿真插件按钮。
- 当前主要仿真器：Vivado XSIM，已核对的版本为 2025.2。
- ModelSim：本机已有安装，功能探测状态见工具记录，不将未测项目视为通过。
- 源文件语言：Verilog/SystemVerilog，当前文件使用 `.sv` 后缀。

## 目录结构

```text
axi_lite_verify/
├── README.md
├── .gitignore
├── rtl/
│   ├── byte_select.sv       字节选择器
│   ├── counter8.sv          8 位计数器
│   └── axi_lite_regs.sv     AXI4-Lite 寄存器外设
├── tb/
│   ├── hello.sv             最小仿真
│   ├── probe_t1.sv          基础 SystemVerilog 功能探测
│   ├── tb_byte_select.sv    字节选择器测试
│   ├── tb_counter8.sv       计数器自检
│   └── tb_top.sv            Driver、Monitor、参考模型、Scoreboard 和测试用例
├── sim/
│   ├── run_hello.bat        Hello 运行脚本
│   └── run_counter8.bat     计数器运行脚本
├── docs/
│   ├── spec_v1.md           外设规格
│   ├── test_plan.md         测试计划与结果记录
│   ├── tool_matrix.md       工具能力记录
│   ├── axi_lite_basic.md    协议笔记
│   ├── learing_log*.md      学习过程及 Bug 记录
│   └── images/             读写时序图
└── results/                第四周回归报告与逐种子统计
```

## 外设规格

| 地址 | 寄存器 | 属性 | 复位值 |
|---|---|---|---|
| `0x00` | CTRL | RW | `0x00000000` |
| `0x04` | SCRATCH | RW | `0x00000000` |
| `0x08` | ID | RO | `0xA1B2C3D4` |
| `0x0C` | FLAGS | W1C | `0x0000000F` |

地址宽 8 位，数据宽 32 位，WSTRB 宽 4 位。每个方向最多一笔未完成事务，读写方向可并行；AW 与 W 独立接收。AWPROT/ARPROT 不参与权限过滤。

成功访问返回 OKAY；写 ID、未定义地址和未对齐地址返回 SLVERR。合法可写地址的零使能写入无副作用；错误地址或 RO 地址不会因为 WSTRB 为零变成成功访问。FLAGS 当前没有硬件事件置位输入，复位后由软件写 1 清位。

详细规则以 [外设规格](docs/spec_v1.md) 为准。

## 运行 AXI 外设仿真

1. 在 VS Code 中打开项目根目录。
2. 确认插件使用 Vivado XSIM，包含 `rtl/axi_lite_regs.sv` 和 `tb/tb_top.sv`，仿真顶层为 `tb_top`。
3. 保存源码，使用已配置的插件仿真按钮重新编译并运行。
4. 查看日志中的通过标志和错误信息。插件显示运行结束并不等于测试通过。

### 第四周回归基线

当前主流程以 D27 结束。检查下列标志是否依次出现，并确认没有 Fatal 或 ERROR。默认参数下仿真在 53,930 ns 结束。D28 的 10 个种子在独立副本中执行，未计入本表。

```text
ALL_DIRECTED_TESTS_PASS
ALL_RANDOM_TESTS_PASS
ALL_COVERAGE_TESTS_PASS
D26_CONCURRENCY_PASS
D27_RESET_RECOVERY_PASS
```

| 整场仿真的响应 | Monitor 握手次数 | Scoreboard 比对通过次数 |
|---|---:|---:|
| 写响应 B | 578 | 578 |
| 读响应 R | 609 | 609 |

统计依据是完整日志中的握手与比对记录。Monitor 和 Scoreboard 在复位时清零，最后一组的 `COUNT_PASS writes=1 reads=6` 只统计最后一次复位后的访问。复位取消了部分尚未完成的请求，详见[通道计数说明](results/week4_regression.md)。

## 验证环境

- **测试用例与 Driver** 在 [tb_top.sv](tb/tb_top.sv) 中先执行 11 组定向测试，再执行随机、覆盖、并发与复位测试。`axi_write` 和 `axi_read` 支持设置 AW/W 发送延迟与 B/R 接收延迟。部分早期用例沿用前序状态，复现基线时应保持调用顺序。
- **Monitor** 在上升沿记录 AW、W、B、AR、R 五个通道实际完成的握手。背压期间不会重复计数。
- **协议检查器** 若上一拍响应受阻，下一拍检查 VALID 和响应载荷保持稳定，包含最终握手拍。
- **功能覆盖** D24 在 W 握手时采样 WSTRB。D25 用已配对的写地址与字节使能采样，支持 W 先于 AW 到达。
- **参考模型** 独立采样总线握手，保存 AW 和 W，用字节掩码计算写入结果，在 AR 握手时保存读快照。模型不读取 DUT 内部寄存器。
- **Scoreboard** 在 B 握手时检查 BRESP，在 R 握手时检查 RRESP 和 RDATA。没有对应期望记录的响应握手也会触发报错。测试结束时可调用 `check_transaction_count` 和 `check_no_pending` 核对数量和未完成事务。

## 当前保留的自检范围

- 复位值、读寄存器、非法地址读响应与读响应背压。
- AW 先到、W 先到、同拍到达，以及半笔写请求不得提前更新寄存器或产生响应。
- B 背压期间保持响应，握手后重新就绪，不复位连续写。
- SCRATCH 零字节使能、`WSTRB=0101` 部分字节写入。
- FLAGS 写 1 清位、写零保持、零字节使能保持。
- 写 ID 返回错误，固定 ID 读回不变。
- 未定义地址和未对齐地址的读写返回错误，错误读返回零。包含零字节使能的错误写用例。
- 错误写之后紧接合法 FLAGS 写，成功响应不继承之前的错误码。




## 学习记录

- [工具功能测试记录](docs/tool_matrix.md)
- [第一天学习日志](docs/learing_log.md)
- [HDLBits 与语法练习记录](docs/learing_log1.md)
- [RTL 与 TB 学习记录](docs/learing_log2.md)
- [AXI 时序与背压学习记录](docs/learing_log3.md)
- [外设复位与读通道学习记录](docs/learing_log4.md)
- [独立写缓冲与响应学习记录](docs/learing_log5.md)
- [寄存器语义与 Bug 学习记录](docs/learing_log6.md)
- [发送延迟、复位与 Monitor](docs/learing_log7.md)
- [参考模型、Scoreboard 与故障注入](docs/learing_log8.md)
- [Driver 解耦与定向回归](docs/learing_log9.md)
- [随机种子与激励复现](docs/learing_log10.md)
- [随机背压与功能覆盖](docs/learing_log11.md)
- [交叉覆盖、读快照与中途复位](docs/learing_log12.md)
- [AXI4-Lite 协议笔记](docs/axi_lite_basic.md)
- [测试计划](docs/test_plan.md)



## 下一阶段目标

1. 将稳定性检查扩展到 AW、W、AR，主动制造请求通道等待并验证检错能力。
2. 检查过早、重复、缺失的响应与未知值，补充不同地址并行读写。
3. 按实际握手汇总覆盖情况，保留故障注入前后的回归证据。


