@echo off
rem /d 表示切换盘符并切换目录,如果没有 /d, 切换盘符时不会切换目录
cd /d "%~dp0"

call xvlog -sv ..\tb\hello.sv
if errorlevel 1 exit /b 1

call xelab hello -s hello_snap
if errorlevel 1 exit /b 1

call xsim hello_snap -R