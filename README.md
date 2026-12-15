# AXI4-Lite 数字 IC 验证学习项目

这个仓库记录我从基础 Verilog/SystemVerilog 实验，逐步搭建 AXI4-Lite 寄存器外设自检验证平台的学习过程。

已完成 AXI4-Lite 寄存器外设和基于 SystemVerilog task 的自检验证环境。D21 定向回归包含 11 组测试，Scoreboard 通过了 35 次写响应和 47 次读响应比对。下一阶段将加入可复现的随机激励和覆盖统计。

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
| D22 起 | 可复现的随机激励、随机时序与功能覆盖 | 计划中 |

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
└── results/                用于保存精选测试证据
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

### D21 定向回归基线

2026-12-15 使用 XSIM 2025.2 完成定向回归，仿真在 5300 ns 结束。以下是从日志中提取的阶段标志。

```text
D9_RESET_PASS
D10_READ_PASS
D11_AW_FIRST_PASS
D12_WRITE_PASS
D13_WRITE_PASS
D15_WRITE_DELAY_PASS
D16_READ_RESET_PASS
D17_MONITOR_PASS
D18_MODEL_PASS
D19_SCOREBOARD_PASS
D20_DRIVER_PASS
ALL_DIRECTED_TESTS_PASS
```

| 整场仿真的响应 | Monitor 握手次数 | Scoreboard 比对通过次数 |
|---|---:|---:|
| 写响应 B | 35 | 35 |
| 读响应 R | 47 | 47 |

表中数字来自完整日志。Monitor 和 Scoreboard 的计数器会在复位时清零，所以最后一组的 `COUNT_PASS writes=7 reads=9` 只统计 D20。增加新测试后，整场仿真的时间和次数会随之变化。

## 验证环境

- **测试用例与 Driver** 在 [tb_top.sv](tb/tb_top.sv) 的主 `initial` 中按顺序调用 11 个测试 task。新用例通过 `axi_write` 和 `axi_read` 发起访问，可分别指定 AW 和 W 的发送延迟。部分早期用例沿用前序状态，复现基线时应保持调用顺序。
- **Monitor** 在上升沿记录 AW、W、B、AR、R 五个通道实际完成的握手。背压期间不会重复计数。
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


部分早期定向用例仍直接观察 DUT 内部状态或使用手填期望值，保留了背压稳定性等专项检查。当前复位测试在驱动任务结束后执行。尚未验证事务中途复位，也未统计全部 16 种 WSTRB 的覆盖情况。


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
- [AXI4-Lite 协议笔记](docs/axi_lite_basic.md)
- [测试计划](docs/test_plan.md)



## 下一阶段目标

1. 使用固定种子生成随机写数据与字节使能，记录事务序号并验证激励可复现。
2. 引入随机延迟与响应背压，统计功能覆盖并补充遗漏场景。
3. 验证并发读写、同地址读快照和事务中途复位。


