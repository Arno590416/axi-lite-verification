# 第十二天学习日志

日期：12/17

## 今天的目标

- 实现可复现的随机测试进一步随机化时序
    ——在芯片运行中，主机可能因为内部繁忙而无法立即接收响应，写地址与写数据也可能在不同时刻到达
    Scoreboard增加**协议稳定性检查器（Protocol Checker）**
- 功能覆盖率完整实现
## 实际完成的操作
修改 recv_b、修改 axi_write、修改 axi_read加入背压
新增随机时序测试
task流程：
开启覆盖率采样
       │
       ▼
Seed=2026 随机写读100次
       │
       ▼
查询覆盖率 93.75%
       │
       ▼
寻找遗漏的 WSTRB
       │
       ▼
发现 0100 未覆盖
       │
       ▼
定向补充一次写入和读回
       │
       ▼
重新检查覆盖率 100%
       │
       ▼
检查事务数量与未完成事务
## 今天理解的概念
- 数字IC中两类覆盖率

| 对比项 | 代码覆盖率 Code Coverage | 功能覆盖率 Functional Coverage |
|---|---|---|
| 关注对象 | RTL 代码执行情况 | 设计规格中的功能场景 |
| 覆盖目标 | 语句、分支、翻转、状态机等 | 地址、WSTRB、响应类型等 |
| 目标定义 | 通常由工具分析代码 | 验证工程师根据规格设计 |
| 典型问题 | 这个 if 分支执行过吗？ | 16种 WSTRB 都测试过吗？ |
- **covergroup覆盖组**——一组需要统计的覆盖目标
``` verilog
    covergroup cg_wstrb;
    option.per_instance = 1;//covergrouop内建选项 会为每个cg实例分别记录覆盖率
    endgroup
```
- **coverpoint覆盖点**——需要观察变量取值的目标
``` verilog
    covergroup cg_wstrb;
        cp_strb: coverpoint WSTRB;//名为 cp_strb 的覆盖点，观察 WSTRB
    endgroup
```
- **bins覆盖箱**——记录一个目标值是否出现过
``` verilog
    covergroup cg_wstrb;

        cp_strb: coverpoint WSTRB {
            bins masks[] = {[0:15]};
        }
    endgroup
```
> 这是属于bins关键字的sv语法，作用是创建16个独立的覆盖箱，若为`bins masks = {[0:15]}; `会创建一个包含16种取值的覆盖箱
> bins 是写在 coverpoint 里的，用来定义值的分组及其命中统计。若不显式写 bins，工具也可能按默认规则自动建立 bins。
- **new()**——创建覆盖组实例
``` verilog
    cg_wstrb strb_cov = new();
```
| 名称 | 含义 |
|---|---|
| `cg_wstrb` | 覆盖组类型 |
| `strb_cov` | 覆盖组实例 |
| `new()` | 创建实例 |
- **sample()**——采样 执行一次就观察一次目标值并更新对应的bins
``` verilog
    strb_cov.sample();
```
- **get_inst_coverage()**——获取覆盖率
``` verilog
    $display(
        "Coverage = %0.2f%%",
        strb_cov.get_inst_coverage() //小数点后两位精度的浮点百分数
    );
```
- SystemVerilog 的 bit 是二态变量，只能取 0 或 1，适合表示标志位或普通二进制数据。和 reg 一样，可以在 initial 或 always 等过程块里赋值
- 检查变量有无X/Z态：归约异或^WSTB===x / $isunknown(WSTRB)
> 补充xz的运算法则：

| 另一个输入 | 按位与 `&` | 按位或 `\|` | 按位异或 `^` |
|---|---:|---:|---:|
| `0` | `0` | `X` | `X` |
| `1` | `X` | `1` | `X` |
| `X` 或 `Z` | `X` | `X` | `X` |
## 需要掌握知识

和覆盖率有关的sv语法

## 遇到的问题

D24task里面没有加cov_samples = 0;导致在初步统计cov_samples时会报错(初始为x，x+1后还是x)

## 下一步

