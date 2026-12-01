//==========================================================
// 文件名  : branch_unit.v
// 模块名  : branch_unit
// 功能    : 分支条件比较：beq 相等跳，bne 不等跳
// 作者    : 员工四（独立全流程）
// 日期    : 2026-12-01
// 接口版本: v1.0（docs/interface.md §2.7）
// 说明    : 真模块，不是一根线。branch_op=11 是非法编码，给安全值 0。
//==========================================================
`timescale 1ns / 1ps

module branch_unit (
    input  wire [31:0] a,
    input  wire [31:0] b,
    input  wire [1:0]  branch_op,
    output reg         taken
);

    always @(*) begin
        case (branch_op)
            2'b00: taken = 1'b0;            // 不分支
            2'b01: taken = (a == b);        // beq
            2'b10: taken = (a != b);        // bne
            default: taken = 1'b0;          // 非法编码
        endcase
    end

endmodule
