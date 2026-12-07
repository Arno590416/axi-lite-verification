`timescale 1ns/1ps
module tb_top;
    reg clk;
    reg reset;

    reg[7:0] AWADDR;
    reg[2:0] AWPROT;
    reg AWVALID;
    wire AWREADY;

    reg[31:0] WDATA;
    reg[3:0] WSTRB;
    reg WVALID;
    wire WREADY;

    wire[1:0] BRESP;
    wire BVALID;
    reg BREADY;

    reg[7:0] ARADDR;
    reg[2:0] ARPROT;
    reg ARVALID;
    wire ARREADY;

    wire[31:0] RDATA;
    wire[1:0] RRESP;
    wire RVALID;
    reg RREADY;

    axi_lite_regs uut (
        .ACLK(clk),
        .ARESETn(reset),

        .AWADDR(AWADDR),
        .AWPROT(AWPROT),
        .AWVALID(AWVALID),
        .AWREADY(AWREADY),

        .WDATA(WDATA),
        .WSTRB(WSTRB),
        .WVALID(WVALID),
        .WREADY(WREADY),

        .BRESP(BRESP),
        .BVALID(BVALID),
        .BREADY(BREADY),

        .ARADDR(ARADDR),
        .ARPROT(ARPROT),
        .ARVALID(ARVALID),
        .ARREADY(ARREADY),

        .RDATA(RDATA),
        .RRESP(RRESP),
        .RVALID(RVALID),
        .RREADY(RREADY)
    );
    always #5 clk = ~clk;

    task check_idle_reset;
        begin
            if (uut.flags_q !== 32'hF)
                $fatal(1, "FLAGS reset value incorrect");
            if (uut.ctrl_q !== 32'h0)
                $fatal(1, "CTRL reset value incorrect");
            if (uut.scratch_q !== 32'h0)
                $fatal(1, "SCRATCH reset value incorrect");
            if (BVALID !== 1'b0)
                $fatal(1, "BVALID reset value incorrect");
            if (RVALID !== 1'b0)
                $fatal(1, "RVALID reset value incorrect");
            
        end
    endtask
    localparam [1:0] RESP_OKAY = 2'b00;
    localparam [1:0] RESP_SLVERR = 2'b10;

    task read_and_check(
        input [7:0] addr,
        input [31:0] expected_data,
        input [1:0] expected_resp
        );
        begin
            @(negedge clk);
            ARADDR = addr;
            ARVALID = 1'b1;
            RREADY = 1'b1;

            @(posedge clk);
            while(!(ARVALID&&ARREADY)) begin
                @(posedge clk);
            end

            @(negedge clk);
            ARVALID = 1'b0;

            @(posedge clk);
            while(!(RVALID&&RREADY)) begin
                @(posedge clk);
            end

            if(RDATA!==expected_data)
            $fatal(1, "READ_DATA_FATAL addr=%h actual=%h expected=%h", addr, RDATA, expected_data);
            if(RRESP!==expected_resp)
            $fatal(1, "READ_RESP_FATAL addr=%h actual=%h expected=%h", addr, RRESP, expected_resp);
            $display("READ_OK addr=%h data=%h resp=%b",addr,RDATA,RRESP);

            @(negedge clk);
            RREADY = 1'b0;
        end
    endtask

    task read_stall_check;
        begin
            @(negedge clk);
            ARADDR = 8'h08;
            ARVALID = 1'b1;
            RREADY =1'b0;

            do @(posedge clk);
            while(!(ARVALID === 1'b1 && ARREADY === 1'b1));

            @(negedge clk);
            ARVALID= 1'b0;

            do @(posedge clk);
            while (RVALID!== 1'b1);
            
            repeat(5) begin
                if(RVALID!== 1'b1)
                    $fatal(1,"STALL_FAIL:RVALID dropped");
                if(RDATA!== 32'hA1B2C3D4)
                    $fatal(1,"STALL_FAIL:RDATA = %h",RDATA);
                if(RRESP!== 2'b00)
                    $fatal(1,"STALL_FAIL:RRESP = %b",RRESP);
                if(ARREADY!== 1'b0)
                    $fatal(1,"STALL_FAIL:accepted anothor read");
                @(negedge clk);
                @(posedge clk);
            end
            @(negedge clk);
            RREADY = 1'b1;

            @(posedge clk);
            if(RVALID!== 1'b1 || RDATA!==32'hA1B2C3D4 || RRESP!==2'b00)
                $fatal(1,"STALL_FAIL:response incorrect at handshake");
            @(negedge clk);
            RREADY = 1'b0;
            if(RVALID!== 1'b0)
                $fatal(1,"STALL_FAIL:RVALID did not drop after handshake");
            $display("READ_STALL_PASS");
        end
    endtask

    initial begin
        clk = 1'b0;
        reset = 1'b1;
        AWADDR = 0;
        AWPROT = 0;
        AWVALID = 0;
        WDATA = 0;
        WSTRB = 0;
        WVALID = 0;
        BREADY = 0;
        ARADDR = 0;
        ARPROT = 0;
        ARVALID = 0;
        RREADY = 0;

        #12;
        reset = 1'b0;
        #1;
        check_idle_reset();

        repeat (2) begin
            @(posedge clk);
            #1;
            check_idle_reset();
        end

        @(negedge clk);
        reset = 1'b1;

        repeat (3) begin
            @(posedge clk);
            #1;
            check_idle_reset();
        end

        $display("D9_RESET_PASS");
        read_and_check(8'h00,32'h00000000, RESP_OKAY);
        read_and_check(8'h04,32'h00000000, RESP_OKAY);
        read_and_check(8'h08, 32'hA1B2C3D4, RESP_OKAY);
        read_and_check(8'h0C, 32'h0000000F, RESP_OKAY);

        read_and_check(8'h10,32'h00000000,2'b10);
        read_and_check(8'h14,32'h00000000,2'b10);

        read_stall_check();
        read_and_check(8'h08, 32'hA1B2C3D4, RESP_OKAY);
        $display("D10_READ_PASS");
        $finish;
    end

    initial begin
        #1000;
        $fatal(1, "TB timeout");
    end
endmodule