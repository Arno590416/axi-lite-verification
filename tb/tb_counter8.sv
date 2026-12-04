`timescale 1ns/1ps
module tb_counter8;
  reg clk;
  reg reset;
  reg enable;
  wire [7:0] count;

  counter8 uut (
    .clk(clk),
    .reset(reset),
    .enable(enable),
    .count(count)
  );

  always #5 clk = ~clk;
  
  // 时钟周期任务
  task tick;
    begin
      @(posedge clk);//每次上升沿触发
      #1;//等待1个时间单位，确保计数器的输出稳定
    end
  endtask

  initial begin
    clk = 1'b0;
    reset = 1'b0;
    enable = 1'b0;

    reset = 1'b1;//持续保持复位
    tick();
    if (count !== 8'h00)
      $fatal(1, "Reset failed: count=%h, expected 00", count);

    reset = 1'b0;//释放复位
    enable = 1'b1;
    repeat (3) tick();
    if (count !== 8'h03)
      $fatal(1, "Counting failed: count=%h, expected 03", count);

    enable = 1'b0;
    repeat (2) tick();
    if (count !== 8'h03)
      $fatal(1, "Enable hold failed: count=%h, expected 03", count);

    reset = 1'b1;
    enable = 1'b1;
    tick();
    if (count !== 8'h00)
      $fatal(1, "Reset priority failed: count=%h, expected 00", count);

    reset = 1'b0;
    repeat (255) tick();
    if (count !== 8'hff)
      $fatal(1, "Pre-wrap count failed: count=%h, expected ff", count);

    tick();
    if (count !== 8'h00)
      $fatal(1, "Overflow wrap failed: count=%h, expected 00", count);

    $display("COUNTER8_PASS");
    $finish;
  end
  initial begin
    #3000;
    $fatal(1,"simulation timeout");
  end
endmodule
