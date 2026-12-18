# 第十三天学习日志

日期：12/18

## 今天的目标

- 交叉覆盖Cross Coverage的实现
## 实际完成的操作

## 今天理解的概念
- 为什么需要交叉覆盖？
  ——对不同寄存器而言，一个测试通过一半WSTRB组合，另一个测试通过剩余的WSTRB组合，此时地址、WSTRB的覆盖率都达到100%，但地址与WSTRB的组合覆盖率只有50%，并未实现全覆盖
- cross 
``` verilog
    covergroup cg_addr_strb;
        option.per_instance = 1;
        //放在ref model的写操作提交里面，采样时可以确保数据和地址属于同一笔写事务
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
## 需要掌握知识



## 遇到的问题



## 下一步

