//==========================================================
// 文件名  : imm_gen.v
// 模块名  : imm_gen
// 功能    : I / S / B / J / U 五种格式的立即数生成
// 日期    : 2026-12-15
// 接口版本: v2.0（docs/interface.md §2.4）
//==========================================================
`timescale 1ns / 1ps

module imm_gen (
    input  wire [31:0] instr,
    input  wire [2:0]  imm_sel,
    output reg  [31:0] imm
);

    localparam [2:0] IMM_I = 3'b000;
    localparam [2:0] IMM_S = 3'b001;
    localparam [2:0] IMM_B = 3'b010;
    localparam [2:0] IMM_J = 3'b011;
    localparam [2:0] IMM_U = 3'b100;

    wire sign = instr[31];

    always @(*) begin
        case (imm_sel)
            IMM_I: imm = {{20{sign}}, instr[31:20]};
            IMM_S: imm = {{20{sign}}, instr[31:25], instr[11:7]};
            IMM_B: imm = {{19{sign}}, instr[31], instr[7],
                          instr[30:25], instr[11:8], 1'b0};
            IMM_J: imm = {{11{sign}}, instr[31], instr[19:12],
                          instr[20], instr[30:21], 1'b0};
            IMM_U: imm = {instr[31:12], 12'd0};
            default: imm = 32'd0;
        endcase
    end

endmodule
