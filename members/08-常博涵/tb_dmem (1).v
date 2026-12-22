`timescale 1ns / 1ps

module tb_dmem();

    reg         clk;
    reg         mem_we;
    reg  [2:0]  mem_op;
    reg  [31:0] addr;
    reg  [31:0] wdata;

    wire [31:0] rdata;

    integer error_cnt;

    localparam F3_B   = 3'b000;
    localparam F3_H   = 3'b001;
    localparam F3_W   = 3'b010;
    localparam F3_LBU = 3'b100;
    localparam F3_LHU = 3'b101;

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
                $display("ERROR: %0s Failed! Expected = %h, Got = %h", test_name, expected, rdata);
                error_cnt = error_cnt + 1;
            end else begin
                $display("PASS: %0s", test_name);
            end
        end
    endtask

    initial begin
        $dumpfile("wave.vcd");
        $dumpvars(0, tb_dmem);

        error_cnt = 0;
        mem_we    = 0;
        mem_op    = F3_W;
        addr      = 32'd0;
        wdata     = 32'd0;
        #10;

        mem_we = 0; mem_op = F3_W; addr = 32'h0000_0000; #1;
        check_rdata(32'h0000_0000, "T1 uninitialized = 0");

        mem_we = 1; mem_op = F3_W; addr = 32'h0000_0000; wdata = 32'h1234_5678; #10;
        mem_we = 0; mem_op = F3_W; #1;
        check_rdata(32'h1234_5678, "T2 write/read addr0");

        mem_we = 1; mem_op = F3_W; addr = 32'h0000_03FC; wdata = 32'hDEAD_BEEF; #10;
        mem_we = 0; mem_op = F3_W; #1;
        check_rdata(32'hDEAD_BEEF, "T3 boundary addr 0x3FC");

        mem_we = 1; mem_op = F3_W; addr = 32'h0000_0000; wdata = 32'hCAFE_BABE; #10;
        mem_we = 0; mem_op = F3_W; #1;
        check_rdata(32'hCAFE_BABE, "T4 same-addr overwrite");

        mem_we = 1; mem_op = F3_W; addr = 32'h0000_0008; wdata = 32'h1122_3344; #10;
        mem_we = 0; mem_op = F3_W; #1;
        check_rdata(32'h1122_3344, "T5 write addr8");

        mem_we = 0; mem_op = F3_W; addr = 32'h0000_0004; #1;
        check_rdata(32'h0000_0000, "T6 neighbor intact");

        mem_we = 0; mem_op = F3_W; addr = 32'h0000_0008; wdata = 32'hFFFF_FFFF; #10;
        mem_op = F3_W; #1;
        check_rdata(32'h1122_3344, "T7 mem_we=0 must not write");

        mem_we = 1; mem_op = F3_W; addr = 32'h0000_0010; wdata = 32'h1122_3344; #10;
        mem_we = 1; mem_op = F3_B; addr = 32'h0000_0011; wdata = 32'h0000_00AA; #10;
        mem_we = 0; mem_op = F3_W; addr = 32'h0000_0010; #1;
        check_rdata(32'h1122_AA44, "T8 sb byte1 keeps other 3 bytes");

        mem_we = 0; mem_op = F3_B; addr = 32'h0000_0011; #1;
        check_rdata(32'hFFFF_FFAA, "T9 lb sign extend 0xAA");

        mem_we = 0; mem_op = F3_LBU; addr = 32'h0000_0011; #1;
        check_rdata(32'h0000_00AA, "T10 lbu zero extend 0xAA");

        if (error_cnt == 0)
            $display("=== tb_dmem PASS: 0 error ===");
        else
            $display("=== tb_dmem FAIL: %0d error ===", error_cnt);

        $finish;
    end

endmodule