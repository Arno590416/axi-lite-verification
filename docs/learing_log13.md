# 第十四天学习日志

日期：12/21

## 今天的目标

五通道稳定性检查与故障注入
## 实际完成的操作
补齐请求通道检查器+新增五通道同时背压测试
把 W 通道规则写成一条 SVA
## 今天理解的概念
- 制造请求通道背压的原理： 
第一笔写请求和读请求
        │
        ▼
产生 BVALID、RVALID
        │
        ▼
保持 BREADY=0、RREADY=0
        │
        ▼
DUT 拉低 AWREADY、WREADY、ARREADY
        │
        ▼
发送第二批 AW、W、AR 请求
        │
        ▼
五个通道同时处于背压状态
- SVA 全称为 SystemVerilog Assertions，即 SystemVerilog 断言
    - 并发断言concurrent assertion——检查跨时钟周期行为
    ``` verilog
    断言名: assert property (
        @(时钟事件)
        disable iff (禁用条件)
        时序规则
    ) else begin
        错误处理;
    end
    ```
    也可以先定义属性再断言：
    ``` verilog
    property 属性名;
        @(posedge clk) disable iff (!reset)
        条件A |=> 条件B;
    endproperty
    断言名: assert property (属性名)
        else $fatal(1, "断言失败");
    ```
    | 语法 | 含义 |
    |---|---|
    | `a_w_hold` | 断言名称 |
    | `assert property` | 检查一个时序属性 |
    | `@(posedge clk)` | 在时钟上升沿采样 |
    | `disable iff (!reset)` | 复位期间禁用检查 |
    | `WVALID && !WREADY` | 当前发生阻塞 |
    | `\|=>` | 对这里的单拍条件，下一拍检查右侧 |
    | `$stable()` | 检查采样值是否与上一拍相同 |
    | `else $fatal` | 断言失败后的处理 |
    |`\|->`| antecedent 成立时检查同一采样周期的 consequent|
- antecedent前件
- consequent后件

| 采样拍 | A \|-> B | A \|=> B |
|---|---|---|
| 第 4 拍 | 若 A 成立，B 必须第 4 拍成立 | 若 A 成立，B 必须第 5 拍成立 |

## 需要掌握知识



## 遇到的问题
手动为W通道注入错误——改变背压时的data，成功报错，日志如下：
MON cycle=6 AR addr=04 prot=000
Fatal: W_HOLD_FAIL cycle=6

采用SVA对W通道检错逻辑进行覆盖，注入错误时正常报错：
Fatal: SVA_W_HOLD_FAIL cycle=6
## 下一步

