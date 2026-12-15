//==========================================================
// 文件名  : alu.v
// 模块名  : alu
// 功能    : 32 位算术逻辑单元，加 / 减 / 与 / 或，其余运算码输出 0
// 作者    : 06 甘文伟
// 日期    : 2026-12-08
// 接口版本: v1.0（docs/interface.md §2.6）
//==========================================================
`timescale 1ns / 1ps

module alu (
    input  wire [31:0] a,
    input  wire [31:0] b,
    input  wire [2:0]  alu_op,
    output reg  [31:0] y
);

    // 纯组合逻辑；case 必须带 default，否则会推断出锁存器
    always @(*) begin
        case (alu_op)
            3'b000: y = a + b;
            3'b001: y = a - b;
            3'b010: y = a & b;
            3'b011: y = a | b;
            default: y = 32'd0;
        endcase
    end

endmodule
