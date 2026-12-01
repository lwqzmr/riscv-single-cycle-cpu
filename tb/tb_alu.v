//==========================================================
// 文件名  : tb_alu.v
// 模块名  : tb_alu
// 功能    : alu 单元测试：加 / 减 / 与 / 或 / 非法码回 0
// 作者    : 员工四（独立全流程）
// 日期    : 2026-12-01
//==========================================================
`timescale 1ns / 1ps

module tb_alu;

    reg  [31:0] a;
    reg  [31:0] b;
    reg  [2:0]  alu_op;
    wire [31:0] y;

    integer err_cnt;

    alu u_alu (
        .a      (a),
        .b      (b),
        .alu_op (alu_op),
        .y      (y)
    );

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

        a = 32'd5; b = 32'd3;
        alu_op = 3'b000; #1; check("5 + 3", y, 32'd8);
        alu_op = 3'b001; #1; check("5 - 3", y, 32'd2);
        alu_op = 3'b010; #1; check("5 & 3", y, 32'd1);
        alu_op = 3'b011; #1; check("5 | 3", y, 32'd7);

        // 进位 / 借位 / 负数
        a = 32'hFFFF_FFFF; b = 32'h0000_0001;
        alu_op = 3'b000; #1; check("0xFFFFFFFF + 1", y, 32'h0000_0000);

        a = 32'd1; b = 32'd2;
        alu_op = 3'b001; #1; check("1 - 2（-1）", y, 32'hFFFF_FFFF);

        a = 32'd3; b = 32'd15;
        alu_op = 3'b010; #1; check("3 & 15", y, 32'd3);
        alu_op = 3'b011; #1; check("3 | 15", y, 32'd15);

        // 非法运算码必须给 0，不能保留上一个结果（否则综合出锁存器）
        alu_op = 3'b111; #1; check("非法 alu_op=111", y, 32'h0000_0000);

        if (err_cnt == 0)
            $display("=== tb_alu PASS: 0 error ===");
        else
            $display("=== tb_alu FAIL: %0d error ===", err_cnt);

        $finish;
    end

endmodule
