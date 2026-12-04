`timescale 1ns / 1ps
module tb_byte_select;
  reg [31:0] data;
  reg [1:0] sel;
  wire [7:0] out;

  byte_select uut (
    .data(data),
    .sel(sel),
    .out(out)
  );

  initial begin 
    // Test case 1
    data = 32'hAABBCCDD; sel = 2'b00; #10;
    $display("Test case 1: data=%h, sel=%b, out=%h", data, sel, out);
    if (out !== 8'hDD) $fatal(1, "Test case 1 failed: out=%h, expected DD", out);
    // Test case 2
    sel = 2'b01; #10;
    $display("Test case 2: data=%h, sel=%b, out=%h", data, sel, out);
    if(out!== 8'hCC) $fatal(1, "Test case 2 failed: out=%h, expected CC", out);
    // Test case 3
     sel = 2'b10; #10;
    $display("Test case 3: data=%h, sel=%b, out=%h", data, sel, out);
    if(out!== 8'hBB) $fatal(1, "Test case 3 failed: out=%h, expected BB", out);

    // Test case 4
     sel = 2'b11; #10;
    $display("Test case 4: data=%h, sel=%b, out=%h", data, sel, out);
    if(out!== 8'hAA) $fatal(1, "Test case 4 failed: out=%h, expected AA", out);

    $finish;
  end
endmodule