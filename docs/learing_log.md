# 第一天学习日志

日期：11/25

## 今天的目标

运行一次 Hello 仿真，了解 AXI4-Lite 的五个通道。

## 实际完成的操作

- 建立了 rtl、tb、sim、docs 文件夹。
- 使用的仿真软件和版本：modelsim+vivado
- 新建并运行了 tb/hello.sv，probe_t1.sv。
- 运行结果：出现 HELLO_PASS/T1_PASS
- 波形检查：尚未检查。

## 今天理解的概念

“驱动一个事务”是测试平台向被测电路提供请求，例如设置写地址、写数据和有效信号。

“检查一个事务”是根据规格判断电路的响应是否正确，例如读回的数据是否符合预期。

目前这是我的初步理解。

## 需要掌握知识
### VIVADO命令行指令
- xvlog 编译/解析.v .sv源文件
``` 
xvlog [-work {worklib}] {file1.v} {file2.v}    #未用-work指定库时用默认的work库
xvlog -sv file1.v file2.sv
```  

- xelab 细化（elaboration）并生成可执行快照
```
xelab [lib1.]{top1}  [lib2.]{top2} [-s {top}] #细化并生成名为{top}的可执行快照
```

- xsim 运行仿真
```
xsim {top} [-R]/[-gui] #运行并自动结束/打开交互式仿真GUI
```
## 遇到的问题

VScode里面digital-ide自带的仿真插件用的是icarus但我没下，图省事直接把相应仿真按钮映射到了vivado上面会调用xsim

## 下一步

