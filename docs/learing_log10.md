# 第十一天学习日志

日期：12/16

## 今天的目标

实现可复现的随机测试

## 实际完成的操作
固定测试SCRATCH寄存器
| 信号 | 设置 |
|---|---|
| AWADDR | 固定 `8'h04` |
| WDATA | 随机 |
| WSTRB | 随机 |
| AW 延迟 | 0 |
| W 延迟 | 0 |
| ARADDR | 固定 `8'h04` |
## 今天理解的概念
- 随机验证&定向验证的区别
  使用$urandom() $urandom_range()加上repeat可以让仿真器自动生成大量不同的激励
- $urandom()
  用于生成32位无符号伪随机数
- $urandom_range()
  用于生成指定范围内的无符号随机整数(含边界)
  ``` $urandom_range(最大值, 最小值) ```
- Seed 随机种子
  用于复现之前的随机测试过程
  使用相同的种子在相同仿真环境和随机调用顺序下，可以重新得到相同的随机<u>序列</u>
``` Verilog
      integer seed;
      reg [31:0] data;
      seed = 2026;
      data = $urandom(seed); //每轮测试初始化一次种子，再循环取随机数
      repeat(100) begin
            data = $urandom(); //如果每次循环都重新设置相同的种子，会反复从同一个随机序列起点开始
      end
```    
- Functional Coverage 功能覆盖率
  在今天的seed==2026的随机数生成wstrb中，100次没有出现0100，覆盖率并非百分百
## 需要掌握知识



## 遇到的问题



## 下一步

