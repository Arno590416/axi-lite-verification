# 第二天学习日志

日期：12/2 12/3 

## 今天的目标

verilog复健

## 实际完成的操作

刷hdlbits

## 今天理解的概念

- module中例化module可以采用位置式，不显示写明被例化module对象的port名，而是在其相应位置上写其对应外层连接

- **可变位置的位选取** 
    ```
    vector[起始位置 +: 位宽]  // 从起始位置向索引增大的方向取
    vector[起始位置 -: 位宽]  // 从起始位置向索引减小的方向取
    eg: in[ sel *4 +:4] === in[ sel * 4 +3 -: 4 ]
    ```

- generate 用来在**编译/展开阶段生成硬件结构**，常用于重复例化模块或按参数选择结构
  <span style="color: gray;">*integer索引用在for循环中 变量在过程块执行时会变化；genvar索引用在generate for循环中 变量每轮会作为一个常量 此时可以使用诸如`[sel*4+3 : sel*4]`的位选取方式*</span>
    ``` 
    genvar i;  //声明生成循环的索引，只在硬件展开时使用
    generate
    for (i = 0; i < 100; i = i + 1) begin : gen_fadd
        full_adder fa (
            .a    (a[i]),
            .b    (b[i]),
            .cin  (carry[i]),
            .sum  (sum[i]),
            .cout (carry[i+1])
        );
    end
    endgenerate
    ```
## 需要掌握知识

位置式例化module、generate语法、可变位选
## 遇到的问题

以上

## 下一步

自编rtl及其tb