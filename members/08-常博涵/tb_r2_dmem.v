

// ============================================================================
// 文件名   : tb_dmem.v
// 模块名   : tb_dmem
// 功能描述 : dmem 模块的自动化测试平台（Testbench）
//            覆盖写使能控制、边界地址（0x0、0x3FC）、小端序字节/半字/字
//            读写、符号/零扩展及邻字不串扰测试
// 作者     : 常博涵（08号）
// 日期     : 2026-12-08
// ============================================================================

`timescale 1ns / 1ps

module tb_dmem();

    reg         clk;
    reg         mem_we;
    reg  [2:0]  mem_op;
    reg  [31:0] addr;
    reg  [31:0] wdata;

    wire [31:0] rdata;

    integer error_cnt;

    localparam OP_LB  = 3'b000;
    localparam OP_LH  = 3'b001;
    localparam OP_LW  = 3'b010;
    localparam OP_LBU = 3'b011;
    localparam OP_LHU = 3'b100;
    localparam OP_SB  = 3'b101;
    localparam OP_SH  = 3'b110;
    localparam OP_SW  = 3'b111;

    dmem u_dmem (
        .clk    (clk),
        .mem_we (mem_we),
        .mem_op (mem_op),
        .addr   (addr),
        .wdata  (wdata),
        .rdata  (rdata)
    );

    initial begin
        clk = 0;
        forever #5 clk = ~clk;
    end

    task check_rdata;
        input [31:0] expected;
        input [255:0] test_name;
        begin
            if (rdata !== expected) begin
                $display("ERROR: %0s Failed! Expected = %h, Got = %h (addr=%h, op=%b)",
                         test_name, expected, rdata, addr, mem_op);
                error_cnt = error_cnt + 1;
            end else begin
                $display("PASS : %0s (Expected = %h, Got = %h)",
                         test_name, expected, rdata);
            end
        end
    endtask

    initial begin
        $dumpfile("wave.vcd");
        $dumpvars(0, tb_dmem);

        error_cnt = 0;
        mem_we    = 0;
        mem_op    = OP_LW;
        addr      = 32'd0;
        wdata     = 32'd0;
        #10;

        $display("--- Test 1: Write Enable Control (mem_we=0) ---");
        mem_we = 0;
        mem_op = OP_SW;
        addr   = 32'h0000_0000;
        wdata  = 32'hAAAA_5555;
        #10;
        mem_we = 0;
        mem_op = OP_LW;
        #1;
        check_rdata(32'h0000_0000, "Test1_No_Write_When_We0");

        $display("--- Test 2: Boundary Word Write/Read at 0x0 ---");
        mem_op = OP_SW;
        addr   = 32'h0000_0000;
        wdata  = 32'h1234_5678;
        mem_we = 1;
        #10;
        mem_we = 0;
        mem_op = OP_LW;
        #1;
        check_rdata(32'h1234_5678, "Test2_Word_0x0");

        $display("--- Test 3: Boundary Word Write/Read at 0x3FC ---");
        mem_op = OP_SW;
        addr   = 32'h0000_03FC;
        wdata  = 32'hDEAD_BEEF;
        mem_we = 1;
        #10;
        mem_we = 0;
        mem_op = OP_LW;
        #1;
        check_rdata(32'hDEAD_BEEF, "Test3_Word_0x3FC");

        $display("--- Test 4: Little-Endian Byte Read lb/lbu ---");
        addr = 32'h0000_0000; mem_op = OP_LBU; #1;
        check_rdata(32'h0000_0078, "Test4_LBU_Byte0");
        addr = 32'h0000_0001; mem_op = OP_LBU; #1;
        check_rdata(32'h0000_0056, "Test4_LBU_Byte1");
        addr = 32'h0000_0002; mem_op = OP_LBU; #1;
        check_rdata(32'h0000_0034, "Test4_LBU_Byte2");
        addr = 32'h0000_0003; mem_op = OP_LBU; #1;
        check_rdata(32'h0000_0012, "Test4_LBU_Byte3");

        $display("--- Test 5: Sign Extension lb/lh vs lbu/lhu ---");
        mem_op = OP_SW;
        addr   = 32'h0000_0004;
        wdata  = 32'h89AB_CDEF;
        mem_we = 1;
        #10;
        mem_we = 0;

        addr = 32'h0000_0004; mem_op = OP_LB;  #1;
        check_rdata(32'hFFFF_FFEF, "Test5_LB_NegByte0");
        addr = 32'h0000_0004; mem_op = OP_LBU; #1;
        check_rdata(32'h0000_00EF, "Test5_LBU_Byte0");

        addr = 32'h0000_0004; mem_op = OP_LH;  #1;
        check_rdata(32'hFFFF_CDEF, "Test5_LH_NegHalf0");
        addr = 32'h0000_0004; mem_op = OP_LHU; #1;
        check_rdata(32'h0000_CDEF, "Test5_LHU_Half0");

        addr = 32'h0000_0006; mem_op = OP_LH;  #1;
        check_rdata(32'hFFFF_89AB, "Test5_LH_NegHalf1");
        addr = 32'h0000_0006; mem_op = OP_LHU; #1;
        check_rdata(32'h0000_89AB, "Test5_LHU_Half1");

        $display("--- Test 6: Halfword Write sh ---");
        mem_op = OP_SW; addr = 32'h0000_0008; wdata = 32'h1122_3344; mem_we = 1; #10;
        mem_op = OP_SH; addr = 32'h0000_0008; wdata = 32'hAAAA_BBCC; mem_we = 1; #10;
        mem_we = 0; mem_op = OP_LW; #1;
        check_rdata(32'h1122_BBCC, "Test6_SH_LowHalf");
        mem_op = OP_SH; addr = 32'h0000_000A; wdata = 32'hDDDD_EEFF; mem_we = 1; #10;
        mem_we = 0; mem_op = OP_LW; #1;
        check_rdata(32'hEEFF_BBCC, "Test6_SH_HighHalf");

        $display("--- Test 7: Byte Write sb & Little-Endian Assembly ---");
        mem_op = OP_SW; addr = 32'h0000_000C; wdata = 32'h0000_0000; mem_we = 1; #10;
        mem_op = OP_SB; addr = 32'h0000_000C; wdata = 32'hFFFF_FF11; mem_we = 1; #10;
        mem_op = OP_SB; addr = 32'h0000_000D; wdata = 32'hFFFF_FF22; mem_we = 1; #10;
        mem_op = OP_SB; addr = 32'h0000_000E; wdata = 32'hFFFF_FF33; mem_we = 1; #10;
        mem_op = OP_SB; addr = 32'h0000_000F; wdata = 32'hFFFF_FF44; mem_we = 1; #10;
        mem_we = 0; mem_op = OP_LW; #1;
        check_rdata(32'h4433_2211, "Test7_SB_Assemble");

        $display("--- Test 8: Same Address Overwrite & Adjacent Word Isolation ---");
        mem_op = OP_SW; addr = 32'h0000_0000; wdata = 32'hCAFE_BABE; mem_we = 1; #10;
        mem_we = 0; mem_op = OP_LW; #1;
        check_rdata(32'hCAFE_BABE, "Test8_Overwrite_0x0");

        mem_op = OP_LW; addr = 32'h0000_0004; #1;
        check_rdata(32'h89AB_CDEF, "Test8_Adjacent_0x4_Intact");

        mem_op = OP_LW; addr = 32'h0000_0008; #1;
        check_rdata(32'hEEFF_BBCC, "Test8_Adjacent_0x8_Intact");

        #10;
        if (error_cnt == 0)
            $display("\nALL TESTS PASSED! (error_cnt = 0)");
        else
            $display("\nTESTS FINISHED WITH %0d ERROR(S)!", error_cnt);

        $finish;
    end

endmodule
