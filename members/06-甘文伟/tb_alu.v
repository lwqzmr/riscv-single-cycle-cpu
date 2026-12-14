//==========================================================
// 文件名  : tb_alu.v
// 模块名  : tb_alu
// 功能    : alu 自测：加减与或、溢出回绕、非法运算码输出 0
// 作者    : 06 甘文伟
// 日期    : 2026-12-08
//==========================================================
`timescale 1ns / 1ps

module tb_alu;

    reg  [31:0] a;
    reg  [31:0] b;
    reg  [2:0]  alu_op;
    wire [31:0] y;

    integer errors;

    alu u_alu (
        .a      (a),
        .b      (b),
        .alu_op (alu_op),
        .y      (y)
    );

    // 用 !== 比对，出现 x / z 也算失败
    task check;
        input [31:0] exp;
        begin
            #1;
            if (y !== exp) begin
                errors = errors + 1;
                $display("FAIL: alu_op=%b a=%h b=%h expected=%h actual=%h",
                         alu_op, a, b, exp, y);
            end else begin
                $display("PASS: alu_op=%b a=%h b=%h y=%h", alu_op, a, b, y);
            end
        end
    endtask

    initial begin
        errors = 0;

        // 加
        a = 32'd5; b = 32'd3; alu_op = 3'b000; check(32'd8);
        // 减
        a = 32'd3; b = 32'd5; alu_op = 3'b001; check(32'hFFFF_FFFE);
        // 与
        a = 32'hF0F0_F0F0; b = 32'h0FF0_0FF0; alu_op = 3'b010; check(32'h00F0_00F0);
        // 或
        a = 32'hF0F0_F0F0; b = 32'h0FF0_0FF0; alu_op = 3'b011; check(32'hFFF0_FFF0);
        // 加法溢出回绕
        a = 32'hFFFF_FFFF; b = 32'd1; alu_op = 3'b000; check(32'h0000_0000);
        a = 32'h7FFF_FFFF; b = 32'd1; alu_op = 3'b000; check(32'h8000_0000);
        // 减法溢出回绕
        a = 32'h8000_0000; b = 32'd1; alu_op = 3'b001; check(32'h7FFF_FFFF);
        // 非法运算码：100 / 101 / 110 / 111 都输出 0
        a = 32'hFFFF_FFFF; b = 32'hFFFF_FFFF;
        alu_op = 3'b100; check(32'd0);
        alu_op = 3'b101; check(32'd0);
        alu_op = 3'b110; check(32'd0);
        alu_op = 3'b111; check(32'd0);

        if (errors == 0)
            $display("=== tb_alu PASS: 0 error ===");
        else
            $display("=== tb_alu FAIL: %0d error ===", errors);
        $finish;
    end

endmodule
