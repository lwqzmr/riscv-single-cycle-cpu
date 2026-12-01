//==========================================================
// 文件名  : imm_gen.v
// 模块名  : imm_gen
// 功能    : I / S / B / J 四种格式的立即数生成，统一符号扩展到 32 位
// 作者    : 员工四（独立全流程）
// 日期    : 2026-12-01
// 接口版本: v1.0（docs/interface.md §2.4）
// 说明    : 位切片表达式逐字取自 docs/research_notes.md 表 2，已用表 2.2
//           的 15 条机器码回代验证。B / J 型位序是打乱的，末尾必须补 1'b0。
//==========================================================
`timescale 1ns / 1ps

module imm_gen (
    input  wire [31:0] instr,
    input  wire [1:0]  imm_sel,
    output reg  [31:0] imm
);

    always @(*) begin
        case (imm_sel)
            // I 型：addi / lw
            2'b00: imm = {{20{instr[31]}}, instr[31:20]};
            // S 型：sw
            2'b01: imm = {{20{instr[31]}}, instr[31:25], instr[11:7]};
            // B 型：beq / bne
            2'b10: imm = {{19{instr[31]}}, instr[31], instr[7],
                          instr[30:25], instr[11:8], 1'b0};
            // J 型：jal
            2'b11: imm = {{11{instr[31]}}, instr[31], instr[19:12],
                          instr[20], instr[30:21], 1'b0};
            default: imm = 32'd0;
        endcase
    end

endmodule
