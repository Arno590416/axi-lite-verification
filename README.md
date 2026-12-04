# AXI4-Lite 数字 IC 验证学习项目

这个仓库记录我从基础 Verilog/SystemVerilog 实验，逐步搭建 AXI4-Lite 寄存器外设自检验证平台的学习过程。

目前处于基础练习与运行脚本整理阶段，尚未实现 AXI4-Lite 外设和验证平台。学习日志、代码、测试脚本会随进度持续更新。

## 当前进度

| 阶段 | 已有成果 | 状态 |
|---|---|---|
| D1 环境搭建 | Hello 仿真、基础 SystemVerilog 功能探测 | 工具记录中 Vivado T0/T1 通过 |
| D2 组合逻辑与位宽 | HDLBits 练习、32 位字节选择器及 TB | 已有代码，选择器 TB 目前打印结果，尚未自动比较 |
| D3 时序与复位 | 带使能和同步复位的 8 位计数器 | 已实现 |
| D4 自动检查 | 计数器自检、错误报告、超时保护 | 已通过仿真和人为错误检测实验 |
| D5 工程整理 | 运行脚本、README、Git 版本记录 | 进行中 |
| 后续 AXI4-Lite 项目 | 协议学习、RTL、分层 TB、随机测试、覆盖统计 | 待开展 |

## 工具环境

- 操作系统：Windows。
- 编辑器：VS Code。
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
│   └── counter8.sv          8 位计数器
├── tb/
│   ├── hello.sv             最小仿真
│   ├── probe_t1.sv          基础 SystemVerilog 功能探测
│   ├── tb_byte_select.sv    字节选择器测试
│   └── tb_counter8.sv       计数器自检
├── sim/
│   ├── run_hello.bat        Hello 运行脚本，仍需整理
│   └── run_counter8.bat     计数器运行脚本
├── docs/                   工具记录和学习日志
└── results/                用于保存精选测试证据
```





## 学习记录

- [工具功能测试记录](docs/tool_matrix.md)
- [第一天学习日志](docs/learing_log.md)
- [HDLBits 与语法练习记录](docs/learing_log1.md)
- [RTL 与 TB 学习记录](docs/learing_log2.md)





## 下一阶段目标

1. 完成 D5 两个运行脚本的验证和新目录复现。
2. 学习 AXI4-Lite 五通道与 VALID/READY 握手。
3. 明确寄存器规格，再实现 RTL 与自检平台。
4. 逐步增加独立 Monitor、参考模型、Scoreboard、背压、复位及覆盖统计。
