//==========================================================
// 文件名  : decoder.v
// 模块名  : decoder
// 功能    : 指令译码（空壳，骨架阶段全部控制信号输出 0）
// 作者    : 待填（1 文件 1 owner）
// 日期    : 2026-12-01
// 接口版本: v1.0（docs/interface.md §2.3）
// 说明    : 真值表已冻结在 docs/research_notes.md 表 3，照抄即可，不许自己另设编码。
//==========================================================
`timescale 1ns / 1ps

module decoder (
    input  wire [31:0] instr,
    output reg         reg_we,
    output reg         mem_we,
    output reg  [1:0]  wb_sel,
    output reg  [1:0]  imm_sel,
    output reg  [2:0]  alu_op,
    output reg         alu_b_sel,
    output reg  [1:0]  branch_op,
    output reg         jump
);

    // 空壳占位：8 个控制信号全部给 0（安全值：不写寄存器、不写内存、不跳转）
    initial begin
        reg_we    = 1'b0;
        mem_we    = 1'b0;
        wb_sel    = 2'b00;
        imm_sel   = 2'b00;
        alu_op    = 3'b000;
        alu_b_sel = 1'b0;
        branch_op = 2'b00;
        jump      = 1'b0;
    end

    // TODO(owner)：按 docs/research_notes.md 表 3 的 10 行逐条译码。
    // 填肉时把上面整段 initial 删掉，改成 always @(*) + case（每个 case 必须有 default）。

endmodule
