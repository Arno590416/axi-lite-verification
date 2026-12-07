`timescale 1ns/1ps

module axi_lite_regs (
    input wire ACLK,
    input wire ARESETn,

    input wire[7:0] AWADDR,
    input wire[2:0] AWPROT,
    input wire AWVALID,
    output wire AWREADY,
    
    input wire[31:0] WDATA,
    input wire[3:0] WSTRB,
    input wire WVALID,
    output wire WREADY,

    output reg[1:0] BRESP,
    output reg BVALID,
    input wire BREADY,

    input wire[7:0] ARADDR,
    input wire[2:0] ARPROT,
    input wire ARVALID,
    output wire ARREADY,

    output reg[31:0] RDATA,
    output reg[1:0] RRESP,
    output reg RVALID,
    input wire RREADY
);
    //可写寄存器
    reg[31:0] ctrl_q;
    reg[31:0] scratch_q;
    reg[31:0] flags_q;
    


    localparam [31:0] ID_VALUE = 32'hA1B2C3D4;

    assign AWREADY = 1'b0;
    assign WREADY = 1'b0;
    assign ARREADY = ARESETn && !RVALID;

    always@(posedge ACLK or negedge ARESETn) begin
        if(!ARESETn) begin
            ctrl_q <= 32'h0;
            scratch_q <= 32'h0;
            flags_q <= 32'hF;

            BVALID <= 1'b0;
            BRESP <= 2'b00;

            RVALID <= 1'b0;
            RRESP <= 2'b00;
            RDATA <= 32'h0;
        end else begin
            if(RVALID && RREADY) 
                RVALID <= 1'b0;
            if(ARVALID&&ARREADY) begin
                RVALID <= 1'b1;
                case(ARADDR)
                    8'h00:begin
                        RDATA <= ctrl_q;
                        RRESP <= 2'b00;
                    end
                    8'h04:begin
                        RDATA <= scratch_q;
                        RRESP <= 2'b00;
                    end
                    8'h08:begin
                        RDATA <= ID_VALUE;
                        RRESP <= 2'b00;
                    end
                    8'h0C:begin
                        RDATA <= flags_q;
                        RRESP <= 2'b00;
                    end
                    default:begin
                        RDATA <= 32'h0;
                        RRESP <= 2'b10;
                    end
                endcase
            end
        end
    end

endmodule