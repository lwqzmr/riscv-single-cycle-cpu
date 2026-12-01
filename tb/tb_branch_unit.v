//==========================================================
// 文件名  : tb_branch_unit.v
// 模块名  : tb_branch_unit
// 功能    : branch_unit 单元测试：00 不跳 / 01 beq / 10 bne / 11 非法
// 作者    : 员工四（独立全流程）
// 日期    : 2026-12-01
//==========================================================
`timescale 1ns / 1ps

module tb_branch_unit;

    reg  [31:0] a;
    reg  [31:0] b;
    reg  [1:0]  branch_op;
    wire        taken;

    integer err_cnt;

    branch_unit u_branch_unit (
        .a         (a),
        .b         (b),
        .branch_op (branch_op),
        .taken     (taken)
    );

    task check;
        input [127:0] name;
        input         got;
        input         exp;
        begin
            if (got !== exp) begin
                $display("FAIL: %0s  got=%b  exp=%b", name, got, exp);
                err_cnt = err_cnt + 1;
            end else begin
                $display("PASS: %0s  = %b", name, got);
            end
        end
    endtask

    initial begin
        err_cnt = 0;

        a = 32'd5; b = 32'd5;
        branch_op = 2'b00; #1; check("00 不跳（相等也一样）", taken, 1'b0);
        branch_op = 2'b01; #1; check("01 beq 相等", taken, 1'b1);
        branch_op = 2'b10; #1; check("10 bne 相等", taken, 1'b0);
        branch_op = 2'b11; #1; check("11 非法", taken, 1'b0);

        a = 32'd5; b = 32'd6;
        branch_op = 2'b01; #1; check("01 beq 不等", taken, 1'b0);
        branch_op = 2'b10; #1; check("10 bne 不等", taken, 1'b1);

        if (err_cnt == 0)
            $display("=== tb_branch_unit PASS: 0 error ===");
        else
            $display("=== tb_branch_unit FAIL: %0d error ===", err_cnt);

        $finish;
    end

endmodule
