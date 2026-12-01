//==========================================================
// 文件名  : imm_gen.v
// 模块名  : imm_gen
// 功能    : 立即数生成（空壳，骨架阶段恒输出 0）
// 作者    : 待填（1 文件 1 owner）
// 日期    : 2026-12-01
// 接口版本: v1.0（docs/interface.md §2.4）
// 说明    : I / S / B / J 四型的位切片表达式已核实，见 docs/research_notes.md 表 2。
//==========================================================
`timescale 1ns / 1ps

module imm_gen (
    input  wire [31:0] instr,
    input  wire [1:0]  imm_sel,
    output reg  [31:0] imm
);

    // 空壳占位：恒 0
    initial begin
        imm = 32'd0;
    end

    // TODO(owner)：按 docs/research_notes.md 表 2 的四条表达式实现。
    // B / J 两型位序是打乱的，末尾必须补 1'b0；写完拿表 2.2 的机器码逐条回代自证。

endmodule
