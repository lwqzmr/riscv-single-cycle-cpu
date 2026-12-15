//==========================================================
// 文件名  : branch_unit.v
// 模块名  : branch_unit
// 功能    : 分支条件比较，支持 RV32I 全部 6 种分支（beq/bne/blt/bge/bltu/bgeu）
// 日期    : 2026-12-15
// 接口版本: v2.0（docs/interface.md §2.7）
//==========================================================
`timescale 1ns / 1ps

module branch_unit (
    input  wire [31:0] a,
    input  wire [31:0] b,
    input  wire [2:0]  branch_op,
    output reg         taken
);

    localparam [2:0] BR_NONE = 3'b000;
    localparam [2:0] BR_BEQ  = 3'b001;
    localparam [2:0] BR_BNE  = 3'b010;
    localparam [2:0] BR_BLT  = 3'b011;
    localparam [2:0] BR_BGE  = 3'b100;
    localparam [2:0] BR_BLTU = 3'b101;
    localparam [2:0] BR_BGEU = 3'b110;

    wire eq  = (a == b);
    wire slt = ($signed(a) < $signed(b));
    wire ult = (a < b);

    always @(*) begin
        case (branch_op)
            BR_NONE: taken = 1'b0;
            BR_BEQ : taken = eq;
            BR_BNE : taken = ~eq;
            BR_BLT : taken = slt;
            BR_BGE : taken = ~slt;
            BR_BLTU: taken = ult;
            BR_BGEU: taken = ~ult;
            default: taken = 1'b0;
        endcase
    end

endmodule
