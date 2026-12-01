//==========================================================
// 文件名  : tb_pc.v
// 模块名  : tb_pc
// 功能    : pc 单元测试：异步复位、每拍装 pc_next
// 作者    : 员工四（独立全流程）
// 日期    : 2026-12-01
// 预期    : 复位期间 pc=0；释放后 pc 依次等于 pc_next；中途拉低 rst_n 立即回 0
//==========================================================
`timescale 1ns / 1ps

module tb_pc;

    reg         clk;
    reg         rst_n;
    reg  [31:0] pc_next;
    wire [31:0] pc;

    integer err_cnt;

    pc u_pc (
        .clk     (clk),
        .rst_n   (rst_n),
        .pc_next (pc_next),
        .pc      (pc)
    );

    initial clk = 1'b0;
    always #5 clk = ~clk;

    task check;
        input [127:0] name;
        input [31:0]  got;
        input [31:0]  exp;
        begin
            if (got !== exp) begin
                $display("FAIL: %0s  got=0x%08X  exp=0x%08X", name, got, exp);
                err_cnt = err_cnt + 1;
            end else begin
                $display("PASS: %0s  = 0x%08X", name, got);
            end
        end
    endtask

    initial begin
        err_cnt = 0;
        rst_n   = 1'b0;
        pc_next = 32'h0000_0100;

        #12;
        check("复位期间 pc", pc, 32'h0000_0000);

        // 释放复位：下一个上升沿装 0x100
        @(negedge clk);
        rst_n = 1'b1;

        @(posedge clk);
        #1;
        check("第 1 拍 pc", pc, 32'h0000_0100);

        pc_next = 32'h0000_0104;
        @(posedge clk);
        #1;
        check("第 2 拍 pc", pc, 32'h0000_0104);

        pc_next = 32'h0000_0108;
        @(posedge clk);
        #1;
        check("第 3 拍 pc", pc, 32'h0000_0108);

        // 异步复位：不等时钟沿，拉低后 #1 就应回 0
        rst_n = 1'b0;
        #1;
        check("异步复位后 pc", pc, 32'h0000_0000);

        if (err_cnt == 0)
            $display("=== tb_pc PASS: 0 error ===");
        else
            $display("=== tb_pc FAIL: %0d error ===", err_cnt);

        $finish;
    end

endmodule
