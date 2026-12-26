`timescale 1ns/1ps
module tb_top;
    // #region 1.信号与变量声明

        // #region AXI接口信号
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
        // #endregion

        // #region Monitor变量
        integer mon_cycle;
        integer mon_aw_count;
        integer mon_w_count;
        integer mon_b_count;
        integer mon_ar_count;
        integer mon_r_count;
        //#endregion

        // #region Reference Model变量
            reg [31:0] ref_ctrl;
            reg [31:0] ref_scratch;
            reg [31:0] ref_flags;

            reg        ref_aw_seen;
            reg [7:0]  ref_awaddr;

            reg        ref_w_seen;
            reg [31:0] ref_wdata;
            reg [3:0]  ref_wstrb;

            reg [31:0] ref_mask;

            reg        ref_b_pending;
            reg [1:0]  exp_bresp;

            reg        ref_r_pending;
            reg [31:0] exp_rdata;
            reg [1:0]  exp_rresp;
        // #endregion
        
        // #region Scoreboard 变量
        integer sb_b_count;//成功比对的写响应数量
        integer sb_r_count;//成功比对的读响应数量

        reg [7:0] ref_araddr;//保存读请求地址
        // #endregion
    // #endregion

    // #region 2.DUT实例化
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
    // #endregion
    
    // #region 3.时钟生成
    always #5 clk = ~clk;
    localparam [1:0] RESP_OKAY = 2'b00;
    localparam [1:0] RESP_SLVERR = 2'b10;
    // #endregion

    // #region 4.公共辅助task

        // #region 暂时手动复位
        task automatic reset_dut(input integer hold_cycles = 2);
            begin
                if(hold_cycles <1)
                    $fatal(1,"RESET_FAIL: hold_cycles must be >= 1");
                @(negedge clk);
                //主设备停止发送请求和接收响应
                AWVALID = 1'b0;
                WVALID  = 1'b0;
                ARVALID = 1'b0;
                BREADY  = 1'b0;
                RREADY  = 1'b0;

                //空闲载荷清零，便于观察波形
                AWADDR  = 8'h00;
                AWPROT  = 3'b000;
                WDATA   = 32'h00000000;
                WSTRB   = 4'b0000;
                ARADDR  = 8'h00;
                ARPROT  = 3'b000;

                //reset复位
                reset   = 1'b0;

                repeat (hold_cycles)begin
                    @(posedge clk);
                    #1;
                    check_idle_reset();
                    if(uut.aw_full !== 1'b0 ||uut.w_full !== 1'b0)
                        $fatal(1,"RESET_FAIL:write buffers not cleared");
                end
                //避开采样上升沿，释放复位
                @(negedge clk);
                reset = 1'b1;
            end
        endtask
        // #endregion

        // #region 检查复位后寄存器的初始值
        task automatic check_idle_reset;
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
        // #endregion
        
        // #region 检查是否有未完成的事务
        task automatic check_no_pending;
            begin

                if(ref_aw_seen   !== 1'b0 ||
                ref_w_seen    !== 1'b0 ||
                ref_b_pending !== 1'b0 ||
                ref_r_pending !== 1'b0)

                    $fatal(1,
                        "PENDING_FAIL time=%0t AW=%b W=%b B=%b R=%b",
                        $time,
                        ref_aw_seen,
                        ref_w_seen,
                        ref_b_pending,
                        ref_r_pending
                    );

            end
        endtask
        // #endregion

        // #region 对比检查Monitor&Scoreboard事务计数器
        task automatic check_transaction_count(
            input integer expected_writes,
            input integer expected_reads
        );
            begin
                // Monitor检查
                if(mon_aw_count !== expected_writes ||
                mon_w_count  !== expected_writes ||
                mon_b_count  !== expected_writes ||
                mon_ar_count !== expected_reads  ||
                mon_r_count  !== expected_reads)
                    $fatal(1,
                        "MON_COUNT_FAIL AW=%0d W=%0d B=%0d AR=%0d R=%0d",
                        mon_aw_count,
                        mon_w_count,
                        mon_b_count,
                        mon_ar_count,
                        mon_r_count
                    );
                // Scoreboard检查
                if(sb_b_count !== expected_writes ||
                sb_r_count !== expected_reads)

                    $fatal(1,
                        "SB_COUNT_FAIL B=%0d R=%0d",
                        sb_b_count,
                        sb_r_count
                    );
                $display(
                    "COUNT_PASS writes=%0d reads=%0d",
                    expected_writes,
                    expected_reads
                );
            end
        endtask
        // #endregion
    // #endregion

    // #region 5.Driver

        // #region 发送写地址
        task automatic send_aw(input[7:0] addr);
            integer wait_cycles;
            begin
                @(negedge clk);
                AWADDR = addr;
                AWPROT = 3'b000;
                AWVALID = 1'b1;

                wait_cycles = 0;
                @(posedge clk);
                while (!(AWVALID === 1'b1 &&
                    AWREADY === 1'b1)) begin

                    wait_cycles = wait_cycles + 1;

                    if (wait_cycles >= 100)
                        $fatal(1,
                            "AW_TIMEOUT addr=%h time=%0t",
                            addr, $time);
                    @(posedge clk);
                end
                @(negedge clk);
                AWVALID = 1'b0;
            end
        endtask
        // #endregion

        // #region 发送写数据
        task automatic send_w(input[31:0] data, input[3:0] strb);
            integer wait_cycles;
            begin
                @(negedge clk);
                WDATA = data;
                WSTRB = strb;
                WVALID = 1'b1;

                wait_cycles = 0;
                @(posedge clk);
                while (!(WVALID === 1'b1 &&
                    WREADY === 1'b1)) begin

                    wait_cycles = wait_cycles + 1;

                    if (wait_cycles >= 100)
                        $fatal(1,
                            "W_TIMEOUT data=%h strb=%h time=%0t",
                            data, strb, $time);
                    @(posedge clk);
                end
                @(negedge clk);
                WVALID = 1'b0;
            end
        endtask
        // #endregion

        // #region 接收写响应
        task automatic recv_b(input integer b_stall=0 );
            integer wait_cycles;
            begin
                @(negedge clk);
                if(b_stall < 0)
                    $fatal(1, "BAD_B_STALL");
                repeat(b_stall) @(negedge clk);
                BREADY = 1'b1;

                wait_cycles = 0;

                @(posedge clk);

                while (!(BVALID === 1'b1 &&
                        BREADY === 1'b1)) begin

                    wait_cycles = wait_cycles + 1;

                    if (wait_cycles >= 100)
                        $fatal(1, "DRV_B_TIMEOUT");

                    @(posedge clk);
                end

                @(negedge clk);
                BREADY = 1'b0;
            end
        endtask
        // #endregion

        // #region AXI 读操作
        task automatic axi_read(
            input [7:0] addr,
            input integer r_stall = 0 //因为ARREADY只在未完成读响应时为低，通常不会测背压
        );
            integer wait_cycles;
            begin
                // 发送读地址
                @(negedge clk);
                ARADDR  = addr;
                ARPROT  = 3'b000;
                ARVALID = 1'b1;
                if(r_stall < 0)
                    $fatal(1,"BAD_R_STALL");
                RREADY = (r_stall == 0);
                // 等待 AR 握手
                wait_cycles = 0;

                @(posedge clk);
                while (!(ARVALID === 1'b1 &&
                        ARREADY === 1'b1)) begin

                    wait_cycles = wait_cycles + 1;

                    if (wait_cycles >= 100)
                        $fatal(1,"DRV_AR_TIMEOUT addr=%h",addr);
                    @(posedge clk);
                end
                // 撤销 ARVALID
                @(negedge clk);
                ARVALID = 1'b0;

                repeat (r_stall) @(negedge clk);
                RREADY = 1'b1;
                // 等待 R 握手
                wait_cycles = 0;

                @(posedge clk);
                while (!(RVALID === 1'b1 &&
                        RREADY === 1'b1)) begin

                    wait_cycles = wait_cycles + 1;
                    if (wait_cycles >= 100)
                        $fatal(1,"DRV_R_TIMEOUT addr=%h",addr);
                    @(posedge clk);
                end
                $display("DRV_READ_DONE addr=%h", addr);
                @(negedge clk);
                RREADY = 1'b0;
            end
        endtask
        // #endregion

        // #region AXI 写操作
        task automatic axi_write(
            input [7:0]  addr,
            input [31:0] data,
            input [3:0]  strb,
            input integer aw_delay = 0,
            input integer w_delay  = 0,
            input integer b_stall  = 0
        );

            begin
                if (aw_delay < 0 || w_delay < 0)
                    $fatal(1, "DRV_NEGATIVE_DELAY");

                fork
                    begin
                        repeat(aw_delay) @(negedge clk);
                        send_aw(addr);
                    end

                    begin
                        repeat(w_delay) @(negedge clk);
                        send_w(data, strb);
                    end

                join
                recv_b(b_stall);

                $display(
                    "DRV_WRITE_DONE addr=%h data=%h strb=%b",
                    addr, data, strb
                );
            end
        endtask
        // #endregion
    // #endregion

    // #region 6.定向检查task
    
        // #region 读操作检查
        task automatic read_and_check(input [7:0] addr,input [31:0] expected_data,input [1:0] expected_resp);
            integer wait_cycles;
            begin
                @(negedge clk);
                ARADDR = addr;
                ARPROT = 3'b000;
                ARVALID = 1'b1;
                RREADY = 1'b1;
                wait_cycles = 0;
                @(posedge clk);
                while(!(ARVALID=== 1'b1&&ARREADY===1'b1)) begin
                    wait_cycles = wait_cycles + 1;
                    if(wait_cycles >= 100)
                        $fatal(1, "AR_TIMEOUT addr=%h time=%0t", addr, $time);
                    @(posedge clk);
                end

                @(negedge clk);
                ARVALID = 1'b0;
                wait_cycles = 0;

                @(posedge clk);
                while(!(RVALID&&RREADY)) begin
                    wait_cycles = wait_cycles + 1;
                    if(wait_cycles >= 100)
                        $fatal(1, "R_TIMEOUT addr=%h time=%0t", addr, $time);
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
        // #endregion

        // #region 带有读通道STALL的读操作检查
        task automatic read_stall_check;
            begin
                @(negedge clk);
                ARADDR = 8'h08;
                ARPROT = 3'b000;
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
        // #endregion
        
        // #region 检查并接收写响应
        task automatic check_b_response(input [1:0] expected_resp);
            begin
            // 调用本任务前，BREADY 应保持为 0
            do @(posedge clk);
            while (BVALID !== 1'b1);

            // 故意不接收，连续观察 5 个下降沿
            repeat (5) begin
                @(negedge clk);
                if (BVALID !== 1'b1)
                    $fatal(1, "B_STALL_FAIL: BVALID dropped");
                if (BRESP !== expected_resp)
                    $fatal(1,
                        "B_STALL_FAIL: actual=%b expected=%b",
                        BRESP, expected_resp);
                if (AWREADY !== 1'b0 ||
                    WREADY  !== 1'b0)
                    $fatal(1,
                        "B_STALL_FAIL: accepted new write");
            end

            // 当前处于下降沿，开始允许接收
            BREADY = 1'b1;

            // 检查真正握手时的响应
            @(posedge clk);
            if (BVALID !== 1'b1 ||
                BRESP  !== expected_resp)
                $fatal(1, "B_RESPONSE_FAIL");

            // 等 DUT 更新后检查响应已撤销
            @(negedge clk);
            BREADY = 1'b0;
            if (BVALID !== 1'b0)
                $fatal(1, "B_RESPONSE_FAIL: BVALID not cleared");
            if (AWREADY !== 1'b1 ||
                WREADY  !== 1'b1)
                $fatal(1, "B_RESPONSE_FAIL: not ready again");
            $display("B_RESPONSE_PASS");
            end
        endtask
        // #endregion

        // #region 写操作检查
        task automatic write_and_check(input [7:0]  addr,input [31:0] data,input [3:0]  strb,input [1:0]  expected_resp);
            begin
                fork
                    send_aw(addr);
                    send_w(data, strb);
                join

                check_b_response(expected_resp);
            end
        endtask
        // #endregion

        // #region 带有delay的写操作检查
        task automatic write_with_delay(
            input [7:0]  addr,
            input [31:0] data,
            input [3:0]  strb,
            input integer aw_delay,
            input integer w_delay,
            input [1:0]  expected_resp
        );
            begin
                if (aw_delay < 0 || w_delay < 0)
                    $fatal(1, "DRIVER_FAIL: negative delay");

                fork
                    begin
                        repeat (aw_delay) @(negedge clk);
                        send_aw(addr);
                    end

                    begin
                        repeat (w_delay) @(negedge clk);
                        send_w(data, strb);
                    end
                join

                check_b_response(expected_resp);
            end
        endtask
        // #endregion

    // #endregion

    // #region 7.Monitor
    //D24: sample WSTRB only during the dedicated SCRATCH test
    bit cov_enable = 0;//控制是否开启覆盖率采样
    bit [15:0] strb_seen;//记录具体哪些 WSTRB 已经出现 是位图Bitmap
    integer cov_samples;//记录实际采样次数

    covergroup cg_wstrb;
        option.per_instance = 1;
        cp_strb: coverpoint WSTRB {
            bins masks[] ={[0:15]};
        }
    endgroup
    cg_wstrb strb_cov = new();
    //D25
    bit d25_enable = 0;
    integer d25_samples;

    covergroup cg_addr_strb;
        option.per_instance = 1;

        cp_addr: coverpoint ref_awaddr {
            bins ctrl    = {8'h00};
            bins scratch = {8'h04};
        }

        cp_mask: coverpoint ref_wstrb {
            bins masks[] = {[0:15]};
        }

        addr_x_mask: cross cp_addr, cp_mask;
    endgroup

    cg_addr_strb cov25 = new();
    always @(posedge clk or negedge reset)begin
        if (!reset) begin
            mon_cycle <= 0;
            mon_aw_count <=0;
            mon_w_count <=0;
            mon_b_count <=0;
            mon_ar_count <=0;
            mon_r_count <=0;
        end else begin
            mon_cycle <= mon_cycle + 1;
            if (AWVALID ===1'b1 && AWREADY === 1'b1)begin
                mon_aw_count <= mon_aw_count + 1;
                $display("MON cycle=%0d AW addr=%h prot=%b", mon_cycle, AWADDR, AWPROT);
            end
            if (WVALID ===1'b1 && WREADY === 1'b1)begin
                mon_w_count <= mon_w_count + 1;
                $display("MON cycle=%0d W data=%h strb=%b", mon_cycle, WDATA, WSTRB);
                if(cov_enable)begin
                    if(^WSTRB === 1'bx)//归约异或，
                        $fatal(1,"D24_UNKNOWN_WSTRB");
                    strb_cov.sample();
                    strb_seen[WSTRB] <= 1'b1;
                    cov_samples <= cov_samples + 1;
                end
            end
            if (BVALID ===1'b1 && BREADY === 1'b1)begin
                mon_b_count <= mon_b_count + 1;
                $display("MON cycle=%0d B resp=%b", mon_cycle, BRESP);
            end
            if (ARVALID ===1'b1 && ARREADY === 1'b1)begin
                mon_ar_count <= mon_ar_count + 1;
                $display("\nMON cycle=%0d AR addr=%h prot=%b", mon_cycle, ARADDR, ARPROT);
            end
            if (RVALID ===1'b1 && RREADY === 1'b1)begin
                mon_r_count <= mon_r_count + 1;
                $display("MON cycle=%0d R data=%h resp=%b", mon_cycle, RDATA, RRESP);
            end
        end
    end 
    // #endregion
    reg aw_held, w_held, ar_held;
    reg [10:0] saved_aw, saved_ar;
    reg [35:0] saved_w;
    integer aw_stalls, w_stalls, ar_stalls;
    
    always @(posedge clk or negedge reset) begin
        if (!reset) begin
            aw_held <= 0;
            w_held  <= 0;
            ar_held <= 0;
            aw_stalls <= 0;
            w_stalls  <= 0;
            ar_stalls <= 0;
        end else begin
            if (aw_held && (AWVALID !== 1'b1 || {AWADDR, AWPROT} !== saved_aw))
                $fatal(1, "AW_HOLD_FAIL cycle=%0d", mon_cycle);
            // if (w_held && (WVALID !== 1'b1 || {WDATA, WSTRB} !== saved_w))
            //     $fatal(1, "W_HOLD_FAIL cycle=%0d", mon_cycle);
            if (ar_held && (ARVALID !== 1'b1 || {ARADDR, ARPROT} !== saved_ar))
                $fatal(1, "AR_HOLD_FAIL cycle=%0d", mon_cycle);

            aw_held <= (AWVALID === 1'b1 && AWREADY === 1'b0);
            w_held  <= (WVALID  === 1'b1 && WREADY  === 1'b0);
            ar_held <= (ARVALID === 1'b1 && ARREADY === 1'b0);

            if (AWVALID === 1'b1 && AWREADY === 1'b0) begin
                saved_aw <= {AWADDR, AWPROT};
                aw_stalls <= aw_stalls + 1;
            end
            if (WVALID === 1'b1 && WREADY === 1'b0) begin
                saved_w <= {WDATA, WSTRB};
                w_stalls <= w_stalls + 1;
            end
            if (ARVALID === 1'b1 && ARREADY === 1'b0) begin
                saved_ar <= {ARADDR, ARPROT};
                ar_stalls <= ar_stalls + 1;
            end
        end
    end
    a_w_hold: assert property (
        @(posedge clk) 
        disable iff (!reset)
        (WVALID && !WREADY) |=> (WVALID && $stable({WDATA, WSTRB}))
    ) else $fatal(1,
     "SVA_W_HOLD_FAIL cycle=%0d", mon_cycle);

    integer b_stalls,r_stalls;
    reg b_held;
    reg r_held;
    reg [1:0] saved_bresp;
    reg [33:0] saved_r;

    always@(posedge clk or negedge reset)begin
        if(!reset)begin
            b_stalls <= 0;
            r_stalls <= 0;
            b_held <= 1'b0;
            r_held <= 1'b0;
        end else begin
            //检查B/R通道是否遵守“阻塞时保持稳定”的规则
            if(b_held && (BVALID !== 1'b1 || BRESP !== saved_bresp))
                $fatal(1,"B_HOLD_FAIL cycle=%0d",mon_cycle);
            if(r_held && (RVALID !== 1'b1 || {RDATA,RRESP} !== saved_r))
                $fatal(1,"R_HOLD_FAIL cycle=%0d",mon_cycle);
            //记录阻塞
            b_held <= (BVALID === 1'b1 && BREADY === 1'b0);
            r_held <= (RVALID === 1'b1 && RREADY === 1'b0);
            if(BVALID === 1'b1 && BREADY === 1'b0)begin
                saved_bresp <= BRESP;
                b_stalls <= b_stalls + 1;
            end
            if(RVALID === 1'b1 && RREADY === 1'b0)begin
                saved_r <= {RDATA,RRESP};
                r_stalls <= r_stalls + 1;
            end
        end 
    end
    // #region 8.Ref Model + Scoreboard
    //使用阻塞赋值来确保在同一时钟周期内的操作顺序正确。
    always @(posedge clk or negedge reset) begin
        if(!reset)begin
            ref_ctrl = 32'h0;
            ref_scratch = 32'h0;
            ref_flags = 32'hF;

            ref_aw_seen = 1'b0;
            ref_awaddr = 8'h00;

            ref_w_seen = 1'b0;
            ref_wdata = 32'h00000000;
            ref_wstrb = 4'b0000;
            ref_mask = 32'h00000000;

            ref_b_pending = 1'b0;
            exp_bresp = RESP_OKAY;

            ref_r_pending = 1'b0;
            exp_rdata = 32'h00000000;
            exp_rresp = RESP_OKAY;

            sb_b_count = 0;
            sb_r_count = 0;
            ref_araddr = 8'h00;
        end else begin
            //Scoreboard B channel
            if(BVALID === 1'b1 && BREADY === 1'b1) begin
                //检查是否存在等待中的写响应
                if(ref_b_pending !== 1'b1)
                    $fatal(1,"SB_UNEXPECTED_B cycle=%0d", mon_cycle);
                //比较实际响应和预期响应
                if(BRESP !== exp_bresp)
                    $fatal(1,"SB_B_FAIL cycle=%0d addr=%h expected=%b actual=%b", mon_cycle, ref_awaddr, exp_bresp, BRESP);
                sb_b_count = sb_b_count + 1;
                $display("SB_B_PASS cycle=%0d addr=%h resp=%b", mon_cycle, ref_awaddr, BRESP);
                ref_b_pending = 1'b0;
            end
            // Scoreboard: R channel
            if(RVALID === 1'b1 && RREADY === 1'b1) begin

                // 检查是否存在等待中的读响应
                if(ref_r_pending !== 1'b1)
                    $fatal(1,
                        "SB_UNEXPECTED_R cycle=%0d",
                        mon_cycle);

                // 比较响应类型
                if(RRESP !== exp_rresp)
                    $fatal(1,
                        "SB_RRESP_FAIL cycle=%0d addr=%h expected=%b actual=%b",
                        mon_cycle, ref_araddr, exp_rresp, RRESP);

                // 比较读取的数据
                if(RDATA !== exp_rdata)
                    $fatal(1,
                        "SB_RDATA_FAIL cycle=%0d addr=%h expected=%h actual=%h",
                        mon_cycle, ref_araddr, exp_rdata, RDATA);

                // 比对成功
                sb_r_count = sb_r_count + 1;
                $display(
                    "SB_R_PASS cycle=%0d addr=%h data=%h resp=%b",
                    mon_cycle, ref_araddr, RDATA, RRESP);
                ref_r_pending = 1'b0;
            end

            //1.AR握手时，按当前模型保存读快照
            //放在写提交之前，实现同拍读写返回写前值
            if(ARVALID === 1'b1 && ARREADY === 1'b1)begin
                ref_r_pending = 1'b1;
                exp_rresp = RESP_OKAY;//默认返回OKAY
                ref_araddr = ARADDR;
                case(ARADDR)
                    8'h00:exp_rdata = ref_ctrl;
                    8'h04:exp_rdata = ref_scratch;
                    8'h08:exp_rdata = 32'hA1B2C3D4;
                    8'h0C:exp_rdata = ref_flags;
                    default:begin
                        exp_rdata = 32'h00000000;
                        exp_rresp = RESP_SLVERR;//读非法地址，返回SLVERR
                    end
                endcase
                $display("REF_READ addr=%h expected_data=%h expected_resp=%b", ARADDR, exp_rdata, exp_rresp);
            end
            //2.提交写操作
            if(ref_aw_seen && ref_w_seen && !ref_b_pending)begin 
                if (d25_enable) begin
                    if (^{ref_awaddr, ref_wstrb} === 1'bx)
                        $fatal(1, "D25_UNKNOWN");
                    cov25.sample();
                    d25_samples = d25_samples + 1;
                end
                ref_mask = {{8{ref_wstrb[3]}},
                            {8{ref_wstrb[2]}},
                            {8{ref_wstrb[1]}},
                            {8{ref_wstrb[0]}} };//ref model采用掩码表达式
                exp_bresp = RESP_OKAY;//默认返回OKAY
                case(ref_awaddr)
                    8'h00:ref_ctrl = (ref_ctrl & ~ref_mask) | (ref_wdata & ref_mask);
                    8'h04:ref_scratch = (ref_scratch & ~ref_mask) | (ref_wdata & ref_mask);
                    8'h0C:ref_flags = (ref_flags & ~(ref_wdata & ref_mask)); 
                    default:exp_bresp = RESP_SLVERR;//写入非法地址，返回SLVERR
                endcase

                ref_aw_seen = 1'b0;
                ref_w_seen = 1'b0;
                ref_b_pending = 1'b1;
                $display("REF_WRITE addr=%h data=%h strb=%b expected_resp=%b", ref_awaddr, ref_wdata, ref_wstrb, exp_bresp);
                $display("REF_STATE ctrl=%h scratch=%h flags=%h", ref_ctrl, ref_scratch, ref_flags);
            end
            //3.响应完成后释放期望记录(由于加入实际值与期望值的比较而不再需要)
            //if(BVALID === 1'b1 && BREADY === 1'b1)ref_b_pending = 1'b0;
            //if(RVALID === 1'b1 && RREADY === 1'b1)ref_r_pending = 1'b0;

            //4.保存写通道的AW和W握手，会在下一拍提交写操作
            if(AWVALID === 1'b1 && AWREADY === 1'b1)begin
                ref_aw_seen = 1'b1;
                ref_awaddr = AWADDR;
            end
            if(WVALID === 1'b1 && WREADY === 1'b1)begin
                ref_w_seen = 1'b1;
                ref_wdata = WDATA;
                ref_wstrb = WSTRB;
            end
        end
    end
    // #endregion

    // #region 9.Testcases

        // #region D9 Test
            task automatic test_reset;
                begin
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

                    $display("D9_RESET_PASS\n");
                end
            endtask
        // #endregion

        // #region D10 Test
            task automatic test_read;
                begin
                    read_and_check(8'h00,32'h00000000, RESP_OKAY);
                    read_and_check(8'h04,32'h00000000, RESP_OKAY);
                    read_and_check(8'h08, 32'hA1B2C3D4, RESP_OKAY);
                    read_and_check(8'h0C, 32'h0000000F, RESP_OKAY);

                    read_and_check(8'h10,32'h00000000,2'b10);
                    read_and_check(8'h14,32'h00000000,2'b10);

                    read_stall_check();
                    read_and_check(8'h08, 32'hA1B2C3D4, RESP_OKAY);
                    $display("D10_READ_PASS\n");
                end
            endtask
        // #endregion

        // #region D11 Test
            task automatic test_aw_w_order;
                begin
                    send_aw(8'h04);
                    if(uut.aw_full !== 1'b1 ||uut.awaddr_q !== 8'h04 || AWREADY !==1'b0 ||uut.w_full !== 1'b0 || WREADY !==1'b1)
                        $fatal(1,"AW_FIRST_FAIL:buffer state incorrect");
                    repeat(5) begin
                        @(posedge clk);
                        #1;
                        if(BVALID !==1'b0)
                            $fatal(1,"AW_FIRST_FAIL:premature response");
                        if(uut.awaddr_q !== 8'h04)
                            $fatal(1,"AW_FIRST_FAIL:address changed");
                        if(uut.scratch_q !== 32'h0)
                            $fatal(1,"AW_FIRST_FAIL:premature register write");
                    end
                    send_w(32'h12345678, 4'b1111);
                    if(uut.aw_full !== 1'b1 ||
                    uut.w_full !== 1'b1 || 
                    uut.awaddr_q !== 8'h04 ||
                    uut.wdata_q !== 32'h12345678 ||
                    uut.wstrb_q !== 4'b1111 )
                    $fatal(1,"AW_FIRST_FAIL:saved payload incorrect");
                    check_b_response(RESP_OKAY);
                    read_and_check(8'h04, 32'h12345678, RESP_OKAY);
                    reset_dut();
                    send_w(32'h87654321, 4'b1111);
                    if(uut.w_full !== 1'b1 || uut.wdata_q !== 32'h87654321 || uut.wstrb_q !== 4'b1111||AWREADY !== 1'b1||
                    WREADY !== 1'b0||uut.aw_full !== 1'b0)
                        $fatal(1,"W_FIRST_FAIL:buffer state incorrect");
                    repeat(5) begin
                        @(posedge clk);
                        #1;
                        if(BVALID !==1'b0)
                            $fatal(1,"W_FIRST_FAIL:premature response");
                        if(uut.wstrb_q !== 4'b1111)
                            $fatal(1,"W_FIRST_FAIL:strobe changed");
                        if(uut.wdata_q !== 32'h87654321)
                            $fatal(1,"W_FIRST_FAIL:data changed");
                        if(uut.scratch_q !== 32'h0)
                            $fatal(1,"W_FIRST_FAIL:premature register write");
                    end
                    send_aw(8'h04);
                    if(uut.aw_full !== 1'b1 ||
                    uut.w_full !== 1'b1 || 
                    uut.awaddr_q !== 8'h04 ||
                    uut.wdata_q !== 32'h87654321 ||
                    uut.wstrb_q !== 4'b1111 )
                    $fatal(1,"W_FIRST_FAIL:saved payload incorrect");
                    // 数据先到
                    check_b_response(RESP_OKAY);
                    read_and_check(8'h04, 32'h87654321, RESP_OKAY);
                    reset_dut();

                    fork
                        send_aw(8'h04);
                        send_w(32'hAABBCCDD, 4'b1111);
                    join
                    if (uut.awaddr_q !== 8'h04 ||
                        uut.wdata_q !== 32'hAABBCCDD ||
                        uut.wstrb_q !== 4'b1111||
                        uut.aw_full !== 1'b1 ||
                        uut.w_full !== 1'b1)
                        $fatal(1, "SIMULTANEOUS_FAIL: buffered payload incorrect");
                    // 同拍到达
                    check_b_response(RESP_OKAY);
                    read_and_check(8'h04, 32'hAABBCCDD, RESP_OKAY);
                    $display("D11_AW_FIRST_PASS\n");
                end
            endtask
        // #endregion

        // #region D12 Test
            task automatic test_write;
                begin
                    fork
                    send_aw(8'h00);
                    send_w(32'h5555AAAA, 4'b1111);
                    join
                    check_b_response(RESP_OKAY);
                    read_and_check(8'h00, 32'h5555AAAA, RESP_OKAY);

                    $display("D12_WRITE_PASS\n");
                end
            endtask
        // #endregion

        // #region D13 Test
            task automatic test_register_features;
                begin
                    reset_dut();
                    send_aw(8'h04);
                    send_w(32'h11223344, 4'b0000);
                    check_b_response(RESP_OKAY);
                    read_and_check(8'h04, 32'h00000000, RESP_OKAY);
                    send_aw(8'h04);
                    send_w(32'hAABBCCDD, 4'b0101);
                    check_b_response(RESP_OKAY);
                    read_and_check(8'h04, 32'h00BB00DD, RESP_OKAY);

                    send_aw(8'h0C);
                    send_w(32'h00000005, 4'b1111);
                    check_b_response(RESP_OKAY);
                    read_and_check(8'h0C, 32'h0000000A, RESP_OKAY);
                    send_aw(8'h0C);
                    send_w(32'h00000000, 4'b1111);
                    check_b_response(RESP_OKAY);
                    read_and_check(8'h0C, 32'h0000000A, RESP_OKAY);
                    reset_dut();
                    send_aw(8'h0C);
                    send_w(32'hFFFFFFFF, 4'b0000);
                    check_b_response(RESP_OKAY);
                    read_and_check(8'h0C, 32'h0000000F, RESP_OKAY);
                    //ID只读测试
                    send_aw(8'h08);
                    send_w(32'h00000000, 4'b1111);
                    check_b_response(RESP_SLVERR);
                    read_and_check(8'h08,32'hA1B2C3D4, RESP_OKAY);
                    reset_dut();
                    // 非法写，预期错误响应
                    send_aw(8'h10);
                    send_w(32'h00000001, 4'b0000);
                    check_b_response(RESP_SLVERR);
                    send_aw(8'h01);
                    send_w(32'h00000001, 4'b0000);
                    check_b_response(RESP_SLVERR);
                    // 中间不能复位：验证下一笔成功响应不会沿用旧错误
                    send_aw(8'h0C);
                    send_w(32'h00000005, 4'b1111);
                    check_b_response(RESP_OKAY);
                    read_and_check(8'h0C, 32'h0000000A, RESP_OKAY);
                    $display("D13_WRITE_PASS\n");
                end
            endtask
        // #endregion

        // #region D15 Test
            task automatic test_write_delay;
                begin
                    write_with_delay(8'h04,32'h11223344,4'b1111, 0, 5, RESP_OKAY);
                    read_and_check(8'h04, 32'h11223344, RESP_OKAY);
                    write_with_delay(8'h04,32'h55667788,4'b1111, 5, 0, RESP_OKAY);
                    read_and_check(8'h04, 32'h55667788, RESP_OKAY);
                    write_with_delay(8'h04,32'hAABBCCDD,4'b1111, 0, 0, RESP_OKAY);
                    read_and_check(8'h04, 32'hAABBCCDD, RESP_OKAY);
                    $display("D15_WRITE_DELAY_PASS\n");
                end
            endtask
        // #endregion

        // #region D16 Test
            task automatic test_recovery;
                begin
                    write_and_check(8'h04,32'h12345678,4'b1111,RESP_OKAY);
                    reset_dut(1);
                    //axi接口读取而非直接看寄存器，验证复位后能正常工作
                    read_and_check(8'h00,32'h00000000, RESP_OKAY);
                    read_and_check(8'h04,32'h00000000, RESP_OKAY);
                    read_and_check(8'h08, 32'hA1B2C3D4, RESP_OKAY);
                    read_and_check(8'h0C, 32'h0000000F, RESP_OKAY);
                    //复位后重新写入，再长复位
                    write_and_check(8'h04,32'hAABBCCDD,4'b1111,RESP_OKAY);
                    read_and_check(8'h04,32'hAABBCCDD, RESP_OKAY);
                    reset_dut(4);
                    read_and_check(8'h04,32'h00000000, RESP_OKAY);
                    read_and_check(8'h08,32'hA1B2C3D4, RESP_OKAY);
                    $display("D16_READ_RESET_PASS\n");
                end
            endtask
        // #endregion

        // #region D17 Test
            task automatic test_monitor;
                begin
                    reset_dut();
                    //地址先到
                    write_with_delay(8'h04,32'h11223344,4'b1111, 0, 5, RESP_OKAY);
                    read_and_check(8'h04, 32'h11223344, RESP_OKAY);
                    //数据先到
                    write_with_delay(8'h04,32'h55667788,4'b1111, 5, 0, RESP_OKAY);
                    read_and_check(8'h04, 32'h55667788, RESP_OKAY);
                    //同时发送
                    write_with_delay(8'h04,32'hAABBCCDD,4'b1111, 0, 0, RESP_OKAY);
                    read_and_check(8'h04, 32'hAABBCCDD, RESP_OKAY);
                    @(negedge clk);//确保计数器更新已经完成
                    $display("MON_SUMMARY AW=%0d W=%0d B=%0d AR=%0d R=%0d", mon_aw_count, mon_w_count, mon_b_count, mon_ar_count, mon_r_count);
                    if(mon_aw_count !== 3 || mon_w_count !== 3 || mon_b_count !== 3 || mon_ar_count !== 3|| mon_r_count !== 3)
                        $fatal(1,"MON_COUNT_FAIL");
                    $display("D17_MONITOR_PASS\n");    
                end
            endtask
        // #endregion

        // #region D18 Test
            task automatic test_reference_model;
                begin
                    reset_dut();
                    write_and_check(
                        8'h04, 32'h11223344, 4'b1111, RESP_OKAY
                    );
                    write_and_check(
                        8'h04, 32'hAABBCCDD, 4'b0101, RESP_OKAY
                    );
                    read_and_check(8'h04, 32'h11BB33DD, RESP_OKAY);

                    write_and_check(
                        8'h0C, 32'h00000005, 4'b1111, RESP_OKAY
                    );
                    read_and_check(8'h0C, 32'h0000000A, RESP_OKAY);

                    // 检查模型自身是否按规格计算
                    @(negedge clk);

                    if (ref_ctrl    !== 32'h00000000 ||
                        ref_scratch !== 32'h11BB33DD ||
                        ref_flags   !== 32'h0000000A)
                        $fatal(1, "REF_MODEL_STATE_FAIL");

                    check_no_pending();

                    $display("D18_MODEL_PASS\n");    
                end
            endtask
        // #endregion

        // #region D19 Test
            task automatic test_scoreboard;
                begin
                    reset_dut();
                    // 1. 正常写入
                    write_and_check(8'h04, 32'h11223344,4'b1111, RESP_OKAY);

                    // 2. 部分字节写入
                    write_and_check(8'h04, 32'hAABBCCDD,4'b0101, RESP_OKAY);

                    // 3. 读取部分写入结果
                    read_and_check(8'h04, 32'h11BB33DD, RESP_OKAY);

                    // 4. 写只读寄存器
                    write_and_check(8'h08, 32'hFFFFFFFF,4'b1111, RESP_SLVERR);

                    // 5. 错误响应之后进行合法 W1C 写入
                    write_and_check(8'h0C, 32'h00000005,4'b1111, RESP_OKAY);

                    // 6. 读取 FLAGS
                    read_and_check(8'h0C, 32'h0000000A, RESP_OKAY);

                    // 7. 非法地址读取
                    read_and_check(8'h10, 32'h00000000, RESP_SLVERR);

                    // 8. 读取 ID
                    read_and_check(8'h08, 32'hA1B2C3D4, RESP_OKAY);

                    @(negedge clk);

                    check_transaction_count(4, 4);

                    // 检查是否还有未完成事务
                    check_no_pending();

                    $display("D19_SCOREBOARD_PASS\n");
                end
            endtask
        // #endregion
        
        // #region D20 Test
            task automatic test_driver;
                begin
                    reset_dut();
                    // 1. AW先到
                    axi_write(8'h04, 32'h11223344, 4'b1111, 0, 5);
                    axi_read(8'h04);

                    // 2. W先到，部分字节写入
                    axi_write(8'h04, 32'hAABBCCDD, 4'b0101, 5, 0);
                    axi_read(8'h04);

                    // 3. AW/W同拍，零字节使能
                    axi_write(8'h04, 32'hFFFFFFFF, 4'b0000);
                    axi_read(8'h04);

                    // 4. 写只读寄存器
                    axi_write(8'h08, 32'hFFFFFFFF, 4'b1111);
                    axi_read(8'h08);

                    // 5. W1C写入
                    axi_write(8'h0C, 32'h00000005, 4'b1111);
                    axi_read(8'h0C);

                    // 6. 非法地址
                    axi_write(8'h10, 32'h12345678, 4'b1111);
                    axi_read(8'h10);

                    // 7. 非对齐地址
                    axi_write(8'h01, 32'h87654321, 4'b1111);
                    axi_read(8'h01);

                    // 8. 检查非法写入是否影响其他寄存器
                    axi_read(8'h04);
                    axi_read(8'h00);

                    @(negedge clk);
                    check_transaction_count(7, 9);
                    // 检查未完成事务
                    check_no_pending();

                    $display("D20_DRIVER_PASS\n");
                end
            endtask
        // #endregion
    
        // #region D22 Random Scratch Test
            task automatic test_random_scratch(
                input integer seed,
                input integer n
            );
                integer i;
                reg [31:0] data;
                reg [3:0] strb;
                begin
                    // 检查测试次数是否合法
                    if (n <= 0)
                        $fatal(1, "D22_BAD_COUNT n=%0d", n);
                    // 每轮测试独立复位
                    reset_dut();
                    $display(
                        "D22_START seed=%0d n=%0d",
                        seed, n
                    );
                    // 初始化随机种子并生成第一笔数据
                    data = $urandom(seed);

                    for (i = 0; i < n; i = i + 1) begin
                        // 后续数据直接获取随机数
                        if (i > 0)
                            data = $urandom();
                        // 随机生成字节使能
                        strb = $urandom_range(15, 0);
                        // 记录本次随机激励
                        $display(
                            "D22_TX i=%0d data=%08h strb=%04b",
                            i, data, strb
                        );
                        // 随机写入
                        axi_write(8'h04, data, strb);
                        // 读回，由Scoreboard自动比对
                        axi_read(8'h04);
                    end

                    @(negedge clk);
                    // 检查事务数量
                    check_transaction_count(n, n);
                    // 检查是否存在未完成事务
                    check_no_pending();
                    $display(
                        "D22_RANDOM_PASS seed=%0d n=%0d",
                        seed, n
                    );
                end
            endtask
        // #endregion

        // #region D23 Test
            task automatic test_random_timing(input integer seed,input integer n);
                integer i,aw_d,w_d,b_d,r_d;
                integer b_before,r_before;
                reg [31:0] data;
                reg [3:0] strb;
                begin
                    if(n <= 0) $fatal(1,"D23_BAD_COUNT");
                    reset_dut();
                    data = $urandom(seed);
                    for (i=0;i<n;i=i+1)begin
                        if(i>0) data = $urandom();
                        strb = $urandom_range(15,0);
                        aw_d = $urandom_range(5,0);
                        w_d = $urandom_range(5,0);
                        b_d = $urandom_range(5,0);
                        r_d = $urandom_range(5,0);
                        $display("D23_TX seed=%0d i=%0d data=%08h strb=%04b aw=%0d w=%0d b=%0d r=%0d",seed,i,data,strb,aw_d,w_d,b_d,r_d);
                        b_before = b_stalls;
                        r_before = r_stalls;
                        axi_write(8'h04,data,strb,aw_d,w_d,b_d);
                        axi_read(8'h04,r_d);
                        if(b_stalls - b_before !== b_d || r_stalls - r_before !== r_d)
                            $fatal(1,"D23_STALL_FAIL i=%0d actual_b=%0d actual_r=%0d",i,b_stalls - b_before,r_stalls - r_before);
                    end
                    check_transaction_count(n,n);
                    check_no_pending();
                    $display("D23_TIMING_PASS seed=%0d B_stalls=%0d R_stalls=%0d",seed,b_stalls,r_stalls);
                end
            endtask
        // #endregion

        // #region D24 Test
            task automatic test_wstrb_coverage;
                integer i,added;
                begin
                    strb_seen = 16'h0000;
                    cov_samples = 0;
                    cov_enable = 1'b1;
                    test_random_scratch(2027, 100);

                    $display("D24_BEFORE samples=%0d seen=%04h coverage=%0.2f%%",
                                         cov_samples,strb_seen,strb_cov.get_inst_coverage());
                    if(cov_samples !==100)
                        $fatal(1,"D24_SAMPLE_COUNT_FAIL, samples=%0d",cov_samples);
                    added = 0;
                    for(i=0;i<16;i=i+1)begin
                        if(strb_seen[i] !== 1'b1)begin
                            $display("D24_HOLE strb=%04b",i[3:0]);
                            axi_write(8'h04,32'hA5C3_5A96, i[3:0]);
                            axi_read(8'h04);
                            added = added + 1;
                        end
                    end
                    cov_enable = 0;
                    check_transaction_count(100 + added, 100 + added);
                    check_no_pending();
                    if(cov_samples !== 100 + added || strb_seen !== 16'hFFFF || strb_cov.get_inst_coverage() < 100.0)
                        $fatal(1,"D24_COVERAGE_FAIL");
                    $display("D24_WSTRB_PASS samples=%0d added=%0d coverage=%0.2f%%",cov_samples,added,strb_cov.get_inst_coverage());
                end
            endtask
        // #endregion
    
        // #region D25 Test
            task automatic test_addr_strb_cross;
            integer i;
            reg [7:0] addr;
            begin
                reset_dut();
                d25_samples = 0;
                d25_enable = 1;

                // A: 0..7 -> CTRL, 8..15 -> SCRATCH
                for (i = 0; i < 16; i = i + 1) begin
                    addr = (i < 8) ? 8'h00 : 8'h04;
                    axi_write(addr, 32'h1122_3344, i[3:0], 0, 2);
                    axi_read(addr);
                end

                $display("D25_A samples=%0d addr=%0.2f%% mask=%0.2f%% cross=%0.2f%%",
                        d25_samples, cov25.cp_addr.get_inst_coverage(),
                        cov25.cp_mask.get_inst_coverage(),
                        cov25.addr_x_mask.get_inst_coverage());
                check_transaction_count(16, 16);
                check_no_pending();
                if (d25_samples !== 16 || cov25.addr_x_mask.get_inst_coverage() != 50.0)
                    $fatal(1, "D25_PHASE_A_FAIL");

                // B: reverse the address assignment
                for (i = 0; i < 16; i = i + 1) begin
                    addr = (i < 8) ? 8'h04 : 8'h00;
                    axi_write(addr, 32'hAABB_CCDD, i[3:0], 2, 0);
                    axi_read(addr);
                end
                d25_enable = 0;
                check_transaction_count(32, 32);
                check_no_pending();
                if (d25_samples !== 32 || cov25.addr_x_mask.get_inst_coverage() != 100.0)
                    $fatal(1, "D25_CROSS_FAIL");

                $display("D25_CROSS_PASS samples=%0d cross=%0.2f%%",
                        d25_samples, cov25.addr_x_mask.get_inst_coverage());
            end
        endtask
        // #endregion
    
        // #region D26 Test
            task automatic test_rw_snapshot(input integer gap);
                reg [31:0] expected;
                begin
                    if (gap < 0 || gap > 2)
                        $fatal(1, "D26_BAD_GAP gap=%0d", gap);

                    reset_dut();
                    axi_write(8'h04, 32'h1122_3344, 4'b1111);
                    expected = (gap <= 1) ? 32'h1122_3344 : 32'hAABB_CCDD;
                    $display("D26_START gap=%0d", gap);

                    fork
                        axi_write(8'h04, 32'hAABB_CCDD, 4'b1111, 0, 0, 5);
                        begin
                            repeat (gap) @(negedge clk);
                            axi_read(8'h04, 2);
                        end
                        begin
                            @(negedge clk);//写任务等到下降沿才会赋值
                            @(posedge clk);//该上升沿才握手
                            if ({AWVALID, AWREADY, WVALID, WREADY} !== 4'b1111 ||
                                AWADDR !== 8'h04)
                                $fatal(1, "D26_AW_W_MISSED gap=%0d", gap);

                            repeat (gap) @(posedge clk);//检查AR握手
                            if ({ARVALID, ARREADY} !== 2'b11 || ARADDR !== 8'h04)
                                $fatal(1, "D26_AR_MISSED gap=%0d", gap);
                            $display("D26_AR gap=%0d cycle=%0d", gap, mon_cycle);

                            repeat (3) @(posedge clk);
                            if ({RVALID, RREADY, BVALID, BREADY} !== 4'b1110)
                                $fatal(1, "D26_OVERLAP_FAIL gap=%0d", gap);
                            if (RDATA !== expected || RRESP !== RESP_OKAY)
                                $fatal(1, "D26_SNAPSHOT_FAIL gap=%0d exp=%h got=%h",
                                    gap, expected, RDATA);
                            $display("D26_R gap=%0d cycle=%0d data=%h", gap, mon_cycle, RDATA);
                        end
                    join

                    read_and_check(8'h04, 32'hAABB_CCDD, RESP_OKAY);
                    check_transaction_count(2, 2);
                    check_no_pending();
                    if (b_stalls !== 5 || r_stalls !== 2)
                        $fatal(1, "D26_STALL_FAIL B=%0d R=%0d", b_stalls, r_stalls);
                    $display("D26_CASE_PASS gap=%0d", gap);
                end
            endtask
        // #endregion
    
        // #region D27 Test
        task automatic d27_recover(input bit w_first);
            begin
                reset_dut();
                repeat (2) begin
                    @(negedge clk);
                    if ({BVALID, RVALID} !== 2'b00)
                        $fatal(1, "D27_STALE_RESPONSE");
                    if ({AWREADY, WREADY, ARREADY} !== 3'b111)
                        $fatal(1, "D27_NOT_READY");
                end
                check_no_pending();
                check_transaction_count(0, 0);

                read_and_check(8'h00, 32'h0000_0000, RESP_OKAY);
                read_and_check(8'h04, 32'h0000_0000, RESP_OKAY);
                read_and_check(8'h08, 32'hA1B2_C3D4, RESP_OKAY);
                read_and_check(8'h0C, 32'h0000_000F, RESP_OKAY);

                //发起新写
                if (w_first) send_w(32'hCAFE_BABE, 4'hF);
                else         send_aw(8'h00);

                repeat (2) begin
                    @(negedge clk);
                    if (BVALID !== 1'b0)
                        $fatal(1, "D27_EARLY_B");
                end

                if (w_first) send_aw(8'h00);
                else         send_w(32'hCAFE_BABE, 4'hF);
                recv_b();

                read_and_check(8'h00, 32'hCAFE_BABE, RESP_OKAY);
                read_and_check(8'h04, 32'h0000_0000, RESP_OKAY);
                check_transaction_count(1, 6);
                check_no_pending();
            end
        endtask
        task automatic test_reset_half(input bit aw_only);
            begin
                reset_dut();
                if (aw_only) send_aw(8'h04);
                else         send_w(32'hDEAD_BEEF, 4'hF);

                if ({ref_aw_seen, ref_w_seen} !== {aw_only, !aw_only} ||
                    {uut.aw_full, uut.w_full} !== {aw_only, !aw_only} ||
                    BVALID !== 1'b0)
                    $fatal(1, "D27_HALF_SETUP_FAIL");

                $display("D27_HALF_SETUP AW=%b W=%b", ref_aw_seen, ref_w_seen);
                d27_recover(aw_only);
                if (aw_only) $display("D27_AW_ONLY_PASS");
                else         $display("D27_W_ONLY_PASS");
            end
        endtask
        task automatic test_reset_response(input bit is_read);
            begin
                reset_dut();
                if (is_read) begin
                    axi_write(8'h04, 32'h1122_3344, 4'hF);//使旧响应与复位值有明显差异
                    @(negedge clk);//只发送AR
                    ARADDR = 8'h04;
                    ARPROT = 3'b000;
                    ARVALID = 1'b1;
                    RREADY = 1'b0;
                    @(posedge clk);//AR握手
                    if ({ARVALID, ARREADY} !== 2'b11)
                        $fatal(1, "D27_AR_MISSED");
                    @(negedge clk);
                    ARVALID = 1'b0;
                    repeat (2) begin
                        @(posedge clk);
                        if ({RVALID, RREADY} !== 2'b10 ||
                            RDATA !== 32'h1122_3344 || RRESP !== RESP_OKAY ||
                            ref_r_pending !== 1'b1)
                            $fatal(1, "D27_R_SETUP_FAIL");
                    end
                    $display("D27_R_STALLED data=%h", RDATA);
                end else begin
                    fork
                        send_aw(8'h04);
                        send_w(32'hDEAD_BEEF, 4'hF);
                    join
                    @(posedge clk);  // 写提交
                    repeat (2) begin
                        @(posedge clk);
                        if ({BVALID, BREADY} !== 2'b10 || BRESP !== RESP_OKAY ||
                            ref_b_pending !== 1'b1 || uut.scratch_q !== 32'hDEAD_BEEF)
                            $fatal(1, "D27_B_SETUP_FAIL");//检查是否 没有写响应但寄存器已经写入
                    end
                    $display("D27_B_STALLED scratch=%h", uut.scratch_q);
                end

                d27_recover(1'b0);
                if (is_read) $display("D27_R_RESET_PASS");
                else         $display("D27_B_RESET_PASS");
            end
        endtask
        // #endregion
    
        // #region D28 Test
            task automatic test_error_isolation;
                integer k;
                begin
                    reset_dut();
                    axi_write(8'h00, 32'h1357_2468, 4'hF);
                    axi_write(8'h04, 32'h89AB_CDEF, 4'hF);
                    axi_write(8'h0C, 32'h0000_0005, 4'h1);

                    for (k = 0; k < 3; k = k + 1) begin
                        case (k)
                            0: write_and_check(8'h08, 32'hFFFF_FFFF, 4'h0, RESP_SLVERR);
                            1: write_and_check(8'h10, 32'hFFFF_FFFF, 4'hF, RESP_SLVERR);
                            2: write_and_check(8'h01, 32'hFFFF_FFFF, 4'hF, RESP_SLVERR);
                        endcase
                        read_and_check(8'h00, 32'h1357_2468, RESP_OKAY);
                        read_and_check(8'h04, 32'h89AB_CDEF, RESP_OKAY);
                        read_and_check(8'h08, 32'hA1B2_C3D4, RESP_OKAY);
                        read_and_check(8'h0C, 32'h0000_000A, RESP_OKAY);
                    end
                    check_transaction_count(6, 12);
                    check_no_pending();
                    $display("D28_ERROR_ISOLATION_PASS");
                end
            endtask

            task automatic test_week4_seed(input integer seed);
                integer i, aw_d, w_d, b_d, r_d, b0, r0;
                reg [7:0] addr;
                reg [31:0] data, rnd;
                reg [3:0] strb;
                begin
                    reset_dut();
                    $display("D28_START seed=%0d", seed);
                    rnd = $urandom(seed);
                    for (i = 0; i < 100; i = i + 1) begin
                        if (i > 0) rnd = $urandom();
                        if (i % 5 == 4)
                            addr = (i % 10 == 4) ? 8'h10 : 8'h01;
                        else begin
                            case ($urandom_range(2, 0))
                                0: addr = 8'h00;
                                1: addr = 8'h04;
                                default: addr = 8'h0C;
                            endcase
                        end
                        case (i % 8)
                            0: data = 32'h0000_0000;
                            1: data = 32'hFFFF_FFFF;
                            2: data = 32'hAAAA_AAAA;
                            3: data = 32'h5555_5555;
                            default: data = rnd;
                        endcase
                        strb = $urandom_range(15, 0);
                        aw_d = $urandom_range(8, 0);
                        w_d  = $urandom_range(8, 0);
                        b_d  = $urandom_range(20, 0);
                        r_d  = $urandom_range(20, 0);
                        $display("D28_TX seed=%0d i=%0d addr=%h data=%h strb=%b aw=%0d w=%0d b=%0d r=%0d",
                                seed, i, addr, data, strb, aw_d, w_d, b_d, r_d);

                        b0 = b_stalls;
                        r0 = r_stalls;
                        axi_write(addr, data, strb, aw_d, w_d, b_d);
                        axi_read(addr, r_d);
                        if (b_stalls - b0 !== b_d || r_stalls - r0 !== r_d)
                            $fatal(1, "D28_STALL_FAIL seed=%0d i=%0d", seed, i);
                    end
                    check_transaction_count(100, 100);
                    check_no_pending();
                    $display("D28_SEED_PASS seed=%0d B_stalls=%0d R_stalls=%0d",
                            seed, b_stalls, r_stalls);
                end
            endtask
        // #endregion
    
        // #region D29 Test
            task automatic test_five_channel_hold(input integer fault = 0);
                begin
                    reset_dut();
                    $display("D29_START fault=%0d", fault);

                    // 第一批事务把响应保留在DUT中
                    @(negedge clk);
                    AWADDR = 8'h04; AWPROT = 0; AWVALID = 1;
                    WDATA = 32'h1122_3344; WSTRB = 4'hF; WVALID = 1;
                    ARADDR = 8'h08; ARPROT = 0; ARVALID = 1;
                    BREADY = 0; RREADY = 0;
                    @(posedge clk);
                    if ({AWREADY, WREADY, ARREADY} !== 3'b111)
                        $fatal(1, "D29_FIRST_NOT_ACCEPTED");
                    @(negedge clk);
                    AWVALID = 0; WVALID = 0; ARVALID = 0;

                    // 第二批事务被DUT阻塞
                    @(negedge clk);
                    AWADDR = 8'h00; AWVALID = 1;
                    WDATA = 32'hAABB_CCDD; WSTRB = 4'h5; WVALID = 1;
                    ARADDR = 8'h04; ARVALID = 1;
                    repeat (2) begin
                        @(posedge clk);
                        if ({AWVALID, WVALID, ARVALID, BVALID, RVALID} !== 5'b11111 ||
                            {AWREADY, WREADY, ARREADY, BREADY, RREADY} !== 5'b00000)
                            $fatal(1, "D29_STALL_NOT_HIT");
                        $display("D29_ALL_STALLED cycle=%0d", mon_cycle);
                    end

                    // 第一批的BR上升沿握手，同时AW,W,AR置1，于下一拍上升沿释放背压
                    @(negedge clk);
                    BREADY = 1; RREADY = 1;
                    @(posedge clk);
                    if ({BVALID, RVALID, AWREADY, WREADY, ARREADY} !== 5'b11000)
                        $fatal(1, "D29_FIRST_RESPONSE_FAIL");

                    // 可选的负测试：在下一个上升沿握手之前破坏一个被阻塞的请求。
                    @(negedge clk);
                    case (fault)
                        0: ;
                        1: AWPROT[0] = ~AWPROT[0];
                        2: WDATA[0]  = ~WDATA[0];
                        3: ARADDR[2] = ~ARADDR[2];
                        default: $fatal(1, "D29_BAD_FAULT");
                    endcase
                    @(posedge clk);//三通道握手
                    if ({AWREADY, WREADY, ARREADY} !== 3'b111)
                        $fatal(1, "D29_SECOND_NOT_ACCEPTED");
                    @(negedge clk);
                    AWVALID = 0; WVALID = 0; ARVALID = 0;
                    if (fault != 0) $fatal(1, "D29_CHECKER_MISSED fault=%0d", fault);

                    // R握手时BVALID被置1，下一拍B握手
                    @(posedge clk);
                    if ({RVALID, RREADY} !== 2'b11) $fatal(1, "D29_SECOND_R_MISSED");
                    @(posedge clk);
                    if ({BVALID, BREADY} !== 2'b11) $fatal(1, "D29_SECOND_B_MISSED");
                    @(negedge clk);
                    BREADY = 0; RREADY = 0;
                    read_and_check(8'h00, 32'h00BB_00DD, RESP_OKAY);
                    check_transaction_count(2, 3);
                    check_no_pending();
                    $display("D29_STALLS AW=%0d W=%0d AR=%0d B=%0d R=%0d",
                            aw_stalls, w_stalls, ar_stalls, b_stalls, r_stalls);
                    if (aw_stalls !== 3 || w_stalls !== 3 || ar_stalls !== 3 ||
                        b_stalls !== 2 || r_stalls !== 3)
                        $fatal(1, "D29_COUNT_FAIL");
                    $display("D29_FIVE_CHANNEL_PASS");
                end
            endtask
        // #endregion

        // #region D30 Test
            wire signed [31:0] aw_out = mon_aw_count - mon_b_count;
            wire signed [31:0] w_out  = mon_w_count  - mon_b_count;
            wire signed [31:0] ar_out = mon_ar_count - mon_r_count;

            bit d30_armed = 0;
            bit pair_prev;//是否上一个周期有AW/W同时握手

            always @(posedge clk or negedge reset) begin
                if (!reset) begin
                    d30_armed <= 1;
                    pair_prev <= 0;
                end else if (d30_armed) begin
                    if ($isunknown({AWVALID, AWREADY, WVALID, WREADY,
                                    BVALID, BREADY, ARVALID, ARREADY, RVALID, RREADY}))
                        $fatal(1, "D30_CTRL_X cycle=%0d", mon_cycle);
                    if (AWVALID && $isunknown({AWADDR, AWPROT}))
                        $fatal(1, "D30_AW_X cycle=%0d", mon_cycle);
                    if (WVALID && $isunknown({WDATA, WSTRB}))
                        $fatal(1, "D30_W_X cycle=%0d", mon_cycle);
                    if (BVALID && $isunknown(BRESP))
                        $fatal(1, "D30_B_X cycle=%0d", mon_cycle);
                    if (ARVALID && $isunknown({ARADDR, ARPROT}))
                        $fatal(1, "D30_AR_X cycle=%0d", mon_cycle);
                    if (RVALID && $isunknown({RDATA, RRESP}))
                        $fatal(1, "D30_R_X cycle=%0d", mon_cycle);

                    if (BVALID && (aw_out !== 1 || w_out !== 1))
                        $fatal(1, "D30_B_CAUSE cycle=%0d AW=%0d W=%0d",
                            mon_cycle, aw_out, w_out);
                    if (RVALID && ar_out !== 1)
                        $fatal(1, "D30_R_CAUSE cycle=%0d AR=%0d", mon_cycle, ar_out);

                    // 检查AW/W同时握手的情况
                    pair_prev <= (aw_out == 1 && w_out == 1);
                    if (BVALID && !pair_prev)
                        $fatal(1, "D30_B_BEFORE_COMMIT cycle=%0d", mon_cycle);
                    if (AWVALID && AWREADY && aw_out !== 0)
                        $fatal(1, "D30_AW_BUSY cycle=%0d", mon_cycle);
                    if (WVALID && WREADY && w_out !== 0)
                        $fatal(1, "D30_W_BUSY cycle=%0d", mon_cycle);
                    if (ARVALID && ARREADY && ar_out !== 0)
                        $fatal(1, "D30_AR_BUSY cycle=%0d", mon_cycle);
                end
            end
            task automatic d30_check_empty;
                begin
                    if (aw_out !== 0 || w_out !== 0 || ar_out !== 0 ||
                        {BVALID, RVALID} !== 2'b00)
                        $fatal(1, "D30_NOT_EMPTY AW=%0d W=%0d AR=%0d BVALID=%b RVALID=%b",
                            aw_out, w_out, ar_out, BVALID, RVALID);
                    check_no_pending();
                end
            endtask

            task automatic test_response_accounting(input integer fault = 0);
                begin
                    reset_dut();
                    $display("D30_START fault=%0d", fault);
                    send_aw(8'h04);
                    if (aw_out !== 1 || w_out !== 0 || ar_out !== 0)
                        $fatal(1, "D30_AW_ONLY_FAIL");

                    if (fault == 1) force BVALID = 1'b0;  // suppress B
                    if (fault == 2) force BVALID = 1'b1;  // no W yet
                    send_w(32'hAABB_CCDD, 4'hF);
                    if (aw_out !== 1 || w_out !== 1)
                        $fatal(1, "D30_PAIR_FAIL");

                    recv_b(3);
                    if (fault != 0) begin
                        release BVALID;
                        $fatal(1, "D30_CHECKER_MISSED fault=%0d", fault);
                    end
                    axi_read(8'h04, 3);
                    repeat (2) @(negedge clk);
                    check_transaction_count(1, 1);
                    d30_check_empty();
                    $display("D30_ACCOUNTING_PASS AW=%0d W=%0d B=%0d AR=%0d R=%0d",
                            mon_aw_count, mon_w_count, mon_b_count, mon_ar_count, mon_r_count);
                end
endtask
        // #endregion
    
        // #region D31 Test
            bit [31:0] c31 [0:96];//两态bit数组 统计97个覆盖项命中次数
            bit [31:0] n31_b,n31_r;//所有仿真完成的写事务数和读事务数
            integer t31_aw,t31_w,wait31_b,wait31_r;//写事务的AW握手周期和W握手周期，单笔B响应等待周期，单笔R响应等待周期
            logic [7:0] a31_w,a31_r;//已握手的写地址和读地址
            logic [3:0] s31;//已握手的写字节使能
            logic [31:0] d31;//已握手的写数据
            bit seen31_aw,seen31_w;//写事务的AW握手和W握手是否已发生
            bit pair31_b,pair31_r,same31,old31;//并发事务是否还在等待B/R完成，并发地址是否相同，是否满足同拍提交读旧值的采样条件
            logic [31:0] snap31,flags31,scratch31;//保存写入前旧值，flags预期值，scratch预期值

            task automatic hit31(input integer k);
                c31[k]=c31[k]+1;
            endtask
            //地址分类
            function automatic integer addr31(input logic [7:0] a);
                case (a)
                    8'h00: addr31 = 0;
                    8'h04: addr31 = 1;
                    8'h08: addr31 = 2;
                    8'h0C: addr31 = 3;
                    default: addr31 = (a[1:0] == 0) ? 4 : 5;
                endcase
            endfunction
            //背压分类
            function automatic integer stall31(input integer n);
                if(n == 0) stall31 = 0;
                else if (n == 1) stall31 = 1;
                else if (n <= 5) stall31 = 2;
                else if (n <= 20) stall31 = 3;
                else stall31 = -1;
            endfunction
            //B握手期间统计
            task automatic write31;
                integer a, ord, st;
                logic [31:0] mask;
                begin 
                    if (!seen31_aw || !seen31_w) $fatal(1,"D31_NO_PAIR");
                    a = addr31(a31_w);
                    ord = (t31_aw < t31_w) ? 0 : (t31_w<t31_aw) ? 1:2;
                    st = stall31(wait31_b);
                    mask = {{8{s31[3]}}, {8{s31[2]}}, {8{s31[1]}}, {8{s31[0]}}};
                    n31_b++;
                    hit31(a);
                    hit31(31 + ord);
                    hit31(34 + (BRESP == RESP_SLVERR));
                    if (st >=0) begin
                        hit31(38 + st);
                        hit31(53 + 4*ord +st);
                    end
                    if (a< 2&& BRESP == RESP_OKAY) begin
                        hit31(12 + s31);
                        hit31(65 + 16*a + s31);
                        if (a == 1)
                            scratch31 = (scratch31 & ~mask) | (d31 & mask);
                    end
                    if (a == 3 && BRESP == RESP_OKAY) begin
                        if(|(flags31 & d31 & mask)) hit31(28);
                        if(d31 == 0 && |(flags31 & mask)) hit31(29);
                        if(|(flags31 & d31 & ~mask)) hit31(30);
                        flags31 = flags31 & ~(d31&mask);
                    end
                    seen31_aw = 0;
                    seen31_w = 0;
                    wait31_b = 0;
                end
            endtask
            always @(posedge clk or negedge reset) begin:monitor31
                integer st;
                if(!reset) begin
                    if(seen31_aw && !seen31_w) hit31(46);
                    if(seen31_w && !seen31_aw) hit31(47);
                    if(wait31_b > 0) hit31(48);
                    if(wait31_r > 0) hit31(49);
                    seen31_aw = 0;
                    seen31_w = 0;
                    wait31_b = 0;
                    wait31_r = 0;
                    pair31_b = 0;
                    pair31_r = 0;
                    flags31 = 32'hF;
                    scratch31 = 32'h0;
                end else if (d30_armed) begin
                    if(AWVALID && AWREADY) begin
                        a31_w = AWADDR;
                        t31_aw = mon_cycle;
                        seen31_aw = 1;
                    end
                    if(WVALID && WREADY) begin
                        d31 = WDATA;
                        s31 = WSTRB;
                        t31_w = mon_cycle;
                        seen31_w = 1;
                    end
                    if(ARVALID && ARREADY) begin
                        a31_r = ARADDR;
                        if(seen31_aw && !pair31_b && !pair31_r) begin
                            pair31_b = 1;
                            pair31_r = 1;
                            same31 = (a31_w == ARADDR);
                            snap31 = scratch31;
                            old31 = same31 && ARADDR == 8'h04 &&
                                aw_out == 1 && w_out == 1 && !BVALID &&
                                s31 == 4'hF && d31 != snap31;
                        end
                    end
                    if(BVALID && !BREADY) wait31_b++;
                    if(RVALID && !RREADY) wait31_r++;
                    if(BVALID && BREADY) begin
                        write31();
                        if(pair31_b) begin
                            pair31_b = 0;
                            if(!pair31_r) begin
                                hit31(same31 ? 50 : 51);
                                if(old31) hit31(52);
                            end
                        end
                    end
                    if(RVALID && RREADY) begin
                        n31_r++;
                        hit31(6 + addr31(a31_r));
                        hit31(36 + (RRESP == RESP_SLVERR));
                        st = stall31(wait31_r);
                        if(st >= 0) hit31(42 + st);
                        wait31_r = 0;
                        if(pair31_r) begin
                            pair31_r = 0;
                            if(old31 && (RDATA !== snap31 || RRESP !== RESP_OKAY))
                                $fatal(1,"D31_OLD_VALUE_FAIL");
                            if(!pair31_b) begin
                                hit31(same31 ? 50 : 51);
                                if(old31) hit31(52);
                            end
                        end
                    end
                end
            end
            //报告
            task automatic report31;
                integer fd, i, base, cross12, cross32;
                string addr[0:5], ord[0:2], st[0:3], label31[0:96];
                begin
                    addr[0]="CTRL"; addr[1]="SCRATCH"; addr[2]="ID";
                    addr[3]="FLAGS"; addr[4]="UNMAPPED"; addr[5]="UNALIGNED";
                    ord[0]="AW_FIRST"; ord[1]="W_FIRST"; ord[2]="SAME_CYCLE";
                    st[0]="0"; st[1]="1"; st[2]="2_5"; st[3]="6_20";
                    for (i=0; i<6; i++) begin
                        label31[i]   = {"WRITE_",addr[i]};
                        label31[6+i] = {"READ_",addr[i]};
                    end
                    for (i=0; i<16; i++)
                        label31[12+i] = $sformatf("RW_WSTRB_%04b",i[3:0]);
                    label31[28]="W1C_CLEAR"; label31[29]="W1C_ZERO_HOLD";
                    label31[30]="W1C_MASKED";
                    for (i=0; i<3; i++) label31[31+i]=ord[i];
                    label31[34]="B_OKAY"; label31[35]="B_SLVERR";
                    label31[36]="R_OKAY"; label31[37]="R_SLVERR";
                    for (i=0; i<4; i++) begin
                        label31[38+i]={"B_STALL_",st[i]};
                        label31[42+i]={"R_STALL_",st[i]};
                    end
                    label31[46]="RESET_AW_ONLY"; label31[47]="RESET_W_ONLY";
                    label31[48]="RESET_B_WAIT"; label31[49]="RESET_R_WAIT";
                    label31[50]="RW_SAME"; label31[51]="RW_DIFFERENT";
                    label31[52]="COMMIT_READ_OLD";
                    for (i=0; i<12; i++)
                        label31[53+i]={ord[i/4],"_X_B_",st[i%4]};
                    for (i=0; i<32; i++)
                        label31[65+i]=$sformatf("%s_X_WSTRB_%04b",addr[i/16],i[3:0]);

                    fd = $fopen("D:/axi_lite_verify/results/coverage.txt","w");
                    if (fd == 0) $fatal(1, "D31_FILE_OPEN_FAIL");
                    base=0; cross12=0; cross32=0;
                    $fdisplay(fd,"D31 v1 | completed B=%0d R=%0d",n31_b,n31_r);
                    for (i=0; i<97; i++) begin
                        if (i==0)  $fdisplay(fd,"[BASE]");
                        if (i==53) $fdisplay(fd,"[ORDER x B_STALL]");
                        if (i==65) $fdisplay(fd,"[RW x WSTRB]");
                        $fdisplay(fd,"%02d %s hits=%0d",i,label31[i],c31[i]);
                        if (c31[i] != 0) begin
                            if (i<53) base++;
                            else if (i<65) cross12++;
                            else cross32++;
                        end
                    end
                    $fdisplay(fd,"BASE=%0d/53 ORDER_B=%0d/12 RW_STRB=%0d/32",base,cross12,cross32);
                    $fclose(fd);
                    $display("D31_REPORT BASE=%0d/53 ORDER_B=%0d/12 RW_STRB=%0d/32 B=%0d R=%0d",
                            base,cross12,cross32,n31_b,n31_r);
                end
            endtask
        // #endregion
    
        // #region D32 Test
            task automatic test_d32_w_reset;
                int unsigned hits_before;
                begin
                    //保存测试前的命中次数
                    hits_before = c31[47];
                    //复用D27的复位测试
                    test_reset_half(1'b0);
                    //检查D31覆盖率是否增加
                    if(c31[47] !== hits_before + 1)
                        $fatal(1,"D32_T16_FAIL before=%0d after=%0d",hits_before,c31[47]);
                    $display("D32_T16_PASS RESET_W_ONLY before=%0d after=%0d",hits_before,c31[47]);
                end
            endtask
        // #endregion
    // #endregion
    // #region 10.主initial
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
        // 定向测试开始
        $display("==============================");
        $display("DIRECTED REGRESSION START");
        $display("==============================");
        // #region D9 实现复位
            test_reset;
        // #endregion
            
        // #region D10 读通道实现
            test_read;
        // #endregion

        // #region D11 写地址&数据实现
            test_aw_w_order;
        // #endregion 

        // #region D12 写提交和B响应实现
            test_write;
        // #endregion

        // #region D13 写通道完善
            test_register_features;
        // #endregion

        // #region D15 写通道独立延时
            test_write_delay;
        // #endregion

        // #region D16 复位参数化与读超时
            test_recovery;
        // #endregion

        // #region D17 Monitor
            test_monitor;    
        // #endregion 
        
        // #region D18 Reference Model
            test_reference_model();
        // #endregion

        // #region D19 Scoreboard
            test_scoreboard();
        // #endregion

        // #region D20 Driver与Scoreboard解耦
            test_driver(); 
        // #endregion
        $display("==============================");
        $display("ALL_DIRECTED_TESTS_PASS");
        $display("==============================");
        // #region D22 随机激励
        $display("==============================");
        $display("RANDOM REGRESSION START");
        $display("==============================");
        test_random_scratch(2026, 100);//验证随机写读
        test_random_scratch(2026, 100);//验证随机序列可复现
        test_random_scratch(2027, 100);//验证不同种子产生不同序列
        // #endregion

        // #region D23 随即时序
        test_random_timing(2028, 100);
        $display("ALL_RANDOM_TESTS_PASS");
        // #endregion

        // #region D24 功能覆盖
        test_wstrb_coverage();
        // #endregion
        
        // #region D25 交叉覆盖
        test_addr_strb_cross();
        $display("ALL_COVERAGE_TESTS_PASS");
        // #endregion
        
        // #region D26 并发读写
        test_rw_snapshot(1);
        test_rw_snapshot(0);
        test_rw_snapshot(2);
        $display("D26_CONCURRENCY_PASS");
        // #endregion
        
        // #region D27 中途复位
        test_reset_half(1'b1);//只收到AW的复位恢复测试
        test_d32_w_reset();//D32覆盖率检查
        test_reset_response(1'b0);  // B stalled
        test_reset_response(1'b1);  // R stalled
        $display("D27_RESET_RECOVERY_PASS");
        // #endregion

        // #region D28 错误写入隔离测试与多种子回归
        test_error_isolation();
        for (integer s = 1; s <= 10; s = s + 1)
            test_week4_seed(s);
        $display("D28_REGRESSION_PASS");
        // #endregion

        // #region D29 五通道协议稳定性检查与初识SVA
            test_five_channel_hold(0);
        // #endregion

        // #region D30 事务计数与响应-请求检查
            d30_check_empty();
            test_response_accounting(0);
        // #endregion
        
        // #region D31 功能覆盖率统计
            report31(); 
        // #endregion
        $finish;
    end
    // #endregion
    
    // #region 11.全局超时保护
    initial begin
        #600000;
        $fatal(1, "TB timeout");
    end
    // #endregion
endmodule