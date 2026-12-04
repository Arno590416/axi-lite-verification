module byte_select(input [31:0]data,[1:0]sel,
output [7:0]out);
assign out = (sel == 2'b00) ? data[7:0] :
             (sel == 2'b01) ? data[15:8] :
             (sel == 2'b10) ? data[23:16] :
             data[31:24];
endmodule