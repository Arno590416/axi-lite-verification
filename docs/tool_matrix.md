| 功能 | 测试文件 | ModelSim 结果 | Vivado 结果 | 备注 |
|---|---|---|---|---|
| T0 基础仿真 | hello.sv | 未测 | 通过 | 时钟、打印、结束 |
| T1 基础 SystemVerilog | probe_t1.sv | 未测 | 通过 | logic、task、数组、随机数、参数 |
| T2 interface 与 clocking block | 后续添加 | 未测 | 未测 | 暂时跳过 |
| T3 class 与约束随机 | 后续添加 | 未测 | 未测 | 进阶阶段 |
| T4 SVA 断言 | 后续添加 | 未测 | 通过 | 学到断言时再测 |
| T5 covergroup | tb_top.sv | 未测 | 通过 | covergroup、sample() 和 get_inst_coverage() |
| T6 UVM | 后续添加 | 未测 | 未测 | 进阶阶段 |