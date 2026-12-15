`timescale 1ns / 1ps

module tb_pc;
    reg         clk;
    reg         rst_n;
    reg         halt;
    reg  [31:0] pc_next;
    wire [31:0] pc;
    integer     errors;

    pc u_dut (
        .clk     (clk),
        .rst_n   (rst_n),
        .halt    (halt),
        .pc_next (pc_next),
        .pc      (pc)
    );

    initial clk = 1'b0;
    always #5 clk = ~clk;

    task check;
        input [31:0] expected;
        input [127:0] tag;
        begin
            if (pc !== expected) begin
                $display("FAIL [%0s]: pc=0x%08h exp=0x%08h", tag, pc, expected);
                errors = errors + 1;
            end
        end
    endtask

    initial begin
        errors  = 0;
        rst_n   = 1'b0;
        halt    = 1'b0;
        pc_next = 32'h0000_0004;
        #2;
        check(32'h0000_0000, "async_rst");

        @(posedge clk); #1;
        check(32'h0000_0000, "rst_hold");

        rst_n = 1'b1;
        @(posedge clk); #1;
        check(32'h0000_0004, "load_4");

        pc_next = 32'h0000_0008;
        @(posedge clk); #1;
        check(32'h0000_0008, "load_8");

        // halt 冻结测试
        halt    = 1'b1;
        pc_next = 32'h0000_0040;
        @(posedge clk); #1;
        check(32'h0000_0008, "halt_freeze");

        halt = 1'b0;
        @(posedge clk); #1;
        check(32'h0000_0040, "halt_release");

        // 运行中途异步复位
        #1; rst_n = 1'b0; #1;
        check(32'h0000_0000, "mid_rst");

        if (errors == 0)
            $display("=== tb_pc PASS: 0 error ===");
        else
            $display("=== tb_pc FAIL: %0d error ===", errors);
        $finish;
    end
endmodule
