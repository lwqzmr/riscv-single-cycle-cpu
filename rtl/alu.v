//==========================================================
// 文件名  : alu.v
// 模块名  : alu
// 功能    : 32 位算术逻辑单元，实现加 / 减 / 与 / 或
// 作者    : 员工四（独立全流程）
// 日期    : 2026-12-01
// 接口版本: v1.0（docs/interface.md §2.6）
// 说明    : alu_op 编码见 interface.md §3.2：000 加 / 001 减 / 010 与 / 011 或。
//           分支/跳转目标、sw/lw 的地址也走加法这一路，000 不能改。
//
//----------------------------------------------------------
// alu_op 与指令的对应关系（十条指令只用到 4 种运算）
//
//   alu_op 运算   谁在用
//   000    加     add；addi；lw/sw 的地址（rs1+imm）；
//                 beq/bne/jal 的目标地址（pc+imm）
//   001    减     sub（靠 funct7=0100000 区分，不靠 funct3）
//   010    与     and（funct3=111）
//   011    或     or （funct3=110）
//
// 两条容易问倒的点：
//   ① add 和 sub 的 funct3 都是 000，只能靠 funct7 区分——见 decoder.v。
//   ② 加法这一路被 5 类指令共用，是全设计复用度最高的电路；
//      它同时也是 lw 的关键路径起点（地址→dmem→写回）。
//==========================================================
`timescale 1ns / 1ps

module alu (
    input  wire [31:0] a,
    input  wire [31:0] b,
    input  wire [2:0]  alu_op,
    output reg  [31:0] y
);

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
