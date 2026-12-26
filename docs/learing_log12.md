# 第十三天学习日志

日期：12/18

## 今天的目标

- 交叉覆盖Cross Coverage的实现
- 并发读写与读快照验证
- 事务中途复位与异常恢复——验证复位能够彻底隔离前后两笔事务。
- 第四周项目验收与多种子回归
## 实际完成的操作
阶段A故意制造50%的交叉覆盖率
阶段B补齐剩余的16种组合
三个实验让同一笔写固定在5拍握手，6拍提交，分别在5、6、7拍发起读请求握手,实现读写并发测试
错误写入隔离测试+10个 Seed 的随机回归
## 今天理解的概念
- 为什么需要交叉覆盖？
  ——对不同寄存器而言，一个测试通过一半WSTRB组合，另一个测试通过剩余的WSTRB组合，此时地址、WSTRB的覆盖率都达到100%，但地址与WSTRB的组合覆盖率只有50%，并未实现全覆盖
- cross 
``` verilog
    covergroup cg_addr_strb;
        option.per_instance = 1;//为每个cg实例单独记、报告覆盖率
        //放在ref model的写操作提交而不是D24的monitor里面，采样时可以确保数据和地址属于同一笔写事务
        // 地址覆盖点
        cp_addr: coverpoint ref_awaddr {
            bins ctrl    = {8'h00};
            bins scratch = {8'h04};
        }

        // 字节使能覆盖点
        cp_mask: coverpoint ref_wstrb {
            bins masks[] = {[0:15]};
        }

        // 交叉覆盖 会生成2*16个交叉覆盖箱
        addr_x_mask: cross cp_addr, cp_mask;
    endgroup
```
- 如何查询交叉覆盖率？
``` verilog
    cg_addr_strb cov25 = new();
    $display("Cross coverage = %0.2f%%", cov25.addr_x_mask.get_inst_coverage());
```
- 读快照
  “读快照”就是读请求被接受那一刻，把寄存器的值记下来，作为这次读事务的返回数据
- 中途复位
    实际工作中复位可能发生在任意事务阶段
## 需要掌握知识



## 遇到的问题
故障注入：复位时aw_full使其保持为1，会在reset_dut里面的检查保错


## 下一步

