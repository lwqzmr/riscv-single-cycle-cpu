//==========================================================
// 文件名  : branch_unit.v
// 模块名  : branch_unit
// 功能    : 分支条件比较（空壳，骨架阶段恒不跳）
// 作者    : 待填（1 文件 1 owner）
// 日期    : 2026-12-01
// 接口版本: v1.0（docs/interface.md §2.7）
// 说明    : 本模块是**真模块**，不是一根线，理由见 docs/research_notes.md 表 5。
//==========================================================
`timescale 1ns / 1ps

module branch_unit (
    input  wire [31:0] a,
    input  wire [31:0] b,
    input  wire [1:0]  branch_op,
    output reg         taken
);

    // 空壳占位：恒不跳
    initial begin
        taken = 1'b0;
    end

    // TODO(owner)：branch_op 00 不跳 / 01 beq 相等跳 / 10 bne 不等跳 / 11 非法给 0。
    // 不许写成 assign taken = 1'b0;，那等于把 beq/bne 废掉。

endmodule
