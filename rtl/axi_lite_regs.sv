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
    //写数据缓冲
    reg aw_full;
    reg[7:0] awaddr_q;
    reg[2:0] awprot_q;

    //写数据缓冲
    reg w_full;
    reg[31:0] wdata_q;
    reg[3:0] wstrb_q;



    localparam [31:0] ID_VALUE = 32'hA1B2C3D4;

    assign AWREADY = ARESETn && !aw_full && !BVALID;
    assign WREADY = ARESETn && !w_full && !BVALID;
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

            aw_full <= 1'b0;
            awaddr_q <= 8'h0;
            awprot_q <= 3'b000;

            w_full <= 1'b0;
            wdata_q <= 32'h0;
            wstrb_q <= 4'b0000;

        end else begin
            //读通道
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
            //写通道
            if(AWVALID&&AWREADY) begin
                awaddr_q <= AWADDR;
                awprot_q <= AWPROT;
                aw_full <= 1'b1;
            end
            if(WVALID&&WREADY) begin
                wdata_q <= WDATA;
                wstrb_q <= WSTRB;
                w_full <= 1'b1;
            end
            if(aw_full && w_full && !BVALID) begin
                case (awaddr_q)
                    8'h00:begin
                        for (int i = 0; i < 4; i++)
                            if (wstrb_q[i])
                                ctrl_q[i*8 +: 8] <= wdata_q[i*8 +: 8];
                        BRESP <= 2'b00;
                    end
                    8'h04:begin
                        for (int i = 0; i < 4; i++)
                            if (wstrb_q[i])
                                 scratch_q[i*8 +: 8] <= wdata_q[i*8 +: 8];
                        BRESP <= 2'b00;
                    end
                    8'h0C:begin
                        for(int i=0;i<4;i++)
                            if(wstrb_q[i])
                                flags_q[i*8 +:8]<=
                                    flags_q[i*8 +: 8] &~wdata_q[i*8 +:8];
                        BRESP <= 2'b00;
                    end
                    default:begin
                        BRESP <= 2'b10;
                    end
                endcase
                aw_full <= 1'b0;
                w_full <= 1'b0;
                BVALID <= 1'b1;
            end
            if(BVALID && BREADY) 
                BVALID <= 1'b0;            
        end
    end

endmodule