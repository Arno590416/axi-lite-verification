rem 关闭命令回显，运行时只显示下面 echo 输出的信息
@echo off
rem 开启本地变量作用域，避免污染全局环境，直到 endlocal 才会清理
setlocal

rem 定义变量 VIVADO_BIN，保存 Vivado 命令行工具所在目录
rem 后面的 %VIVADO_BIN% 会替换成这个路径
set "VIVADO_BIN=D:\Vivado\2025.2\Vivado\bin"

rem %~dp0 表示这个 bat 文件所在的盘符和目录；.. 表示上一级目录
rem 因此这里从 sim 目录切换到项目根目录，并记住原来的目录
pushd "%~dp0.."
rem errorlevel 是上一条命令的返回码；大于等于 1 表示执行失败
if errorlevel 1 exit /b 1

rem 第一步：用 xvlog 编译 SystemVerilog 源文件
rem -sv 表示按 SystemVerilog 语法编译；这里同时编译 RTL 和 testbench
echo [1/3] Compiling...
rem call 用来运行另一个 bat 文件，并在它结束后回到当前脚本继续执行
call "%VIVADO_BIN%\xvlog.bat" -sv rtl/counter8.sv tb/tb_counter8.sv
rem 编译失败就跳转到下面的 :fail 部分，不再继续运行
if errorlevel 1 goto fail

rem 第二步：用 xelab 细化设计，生成可运行的仿真快照
echo [2/3] Elaborating...
rem work.tb_counter8 表示 work 库中的 tb_counter8 顶层模块
rem -s 指定快照名称；-debug typical 保留常用调试信息
rem -timescale 指定仿真的默认时间单位和精度
call "%VIVADO_BIN%\xelab.bat" work.tb_counter8 -s counter8_snap -debug typical -timescale 1ns/1ps
if errorlevel 1 goto fail

rem 第三步：运行刚才生成的 counter8_snap 仿真快照
echo [3/3] Simulating...
rem -runall 表示持续运行，直到 testbench 调用 $finish 或仿真停止
call "%VIVADO_BIN%\xsim.bat" counter8_snap -runall
if errorlevel 1 goto fail

rem 能运行到这里表示上面的命令都返回成功；检查输出中是否有通过标记
echo Simulation command completed. Check for COUNTER8_PASS above.
rem 恢复运行脚本之前所在的目录
popd
rem 结束本地变量作用域
endlocal
rem 返回成功状态 0
exit /b 0

rem 失败时显示错误信息
:fail
echo ERROR: Command failed. Check the messages above.
rem 失败时也恢复目录并清理本地变量
popd
endlocal
rem 返回失败状态 1
exit /b 1