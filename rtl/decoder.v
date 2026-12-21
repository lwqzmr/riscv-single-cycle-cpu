//==========================================================
// 文件名  : decoder.v
// 模块名  : decoder
// 功能    : 完整 RV32IM（40 条 RV32I + 8 条 RV32M = 48 条指令）主译码器
// 日期    : 2026-12-16
// 接口版本: v2.1（docs/interface.md §2.3）
//==========================================================
`timescale 1ns / 1ps

module decoder (
    input  wire [31:0] instr,
    output reg         reg_we,
    output reg         mem_we,
    output reg  [1:0]  wb_sel,
    output reg  [2:0]  imm_sel,
    output reg  [3:0]  alu_op,
    output reg  [1:0]  alu_a_sel,
    output reg         alu_b_sel,
    output reg  [2:0]  branch_op,
    output reg  [1:0]  jump,
    output reg  [2:0]  mem_op,
    output reg  [2:0]  mul_op,
    output reg         halt
);

    localparam [1:0] WB_ALU   = 2'b00;
    localparam [1:0] WB_MEM   = 2'b01;
    localparam [1:0] WB_PC4   = 2'b10;
    localparam [1:0] WB_MUL   = 2'b11;

    localparam [2:0] IMM_I    = 3'b000;
    localparam [2:0] IMM_S    = 3'b001;
    localparam [2:0] IMM_B    = 3'b010;
    localparam [2:0] IMM_J    = 3'b011;
    localparam [2:0] IMM_U    = 3'b100;

    localparam [3:0] ALU_ADD  = 4'b0000;
    localparam [3:0] ALU_SUB  = 4'b0001;
    localparam [3:0] ALU_AND  = 4'b0010;
    localparam [3:0] ALU_OR   = 4'b0011;
    localparam [3:0] ALU_XOR  = 4'b0100;
    localparam [3:0] ALU_SLL  = 4'b0101;
    localparam [3:0] ALU_SRL  = 4'b0110;
    localparam [3:0] ALU_SRA  = 4'b0111;
    localparam [3:0] ALU_SLT  = 4'b1000;
    localparam [3:0] ALU_SLTU = 4'b1001;

    localparam [1:0] A_RS1    = 2'b00;
    localparam [1:0] A_PC     = 2'b01;
    localparam [1:0] A_ZERO   = 2'b10;

    localparam [2:0] BR_NONE  = 3'b000;
    localparam [2:0] BR_BEQ   = 3'b001;
    localparam [2:0] BR_BNE   = 3'b010;
    localparam [2:0] BR_BLT   = 3'b011;
    localparam [2:0] BR_BGE   = 3'b100;
    localparam [2:0] BR_BLTU  = 3'b101;
    localparam [2:0] BR_BGEU  = 3'b110;

    localparam [1:0] JMP_NONE = 2'b00;
    localparam [1:0] JMP_JAL  = 2'b01;
    localparam [1:0] JMP_JALR = 2'b10;

    wire [6:0] opcode = instr[6:0];
    wire [2:0] funct3 = instr[14:12];
    wire [6:0] funct7 = instr[31:25];

    always @(*) begin
        // 默认安全值
        reg_we    = 1'b0;
        mem_we    = 1'b0;
        wb_sel    = WB_ALU;
        imm_sel   = IMM_I;
        alu_op    = ALU_ADD;
        alu_a_sel = A_RS1;
        alu_b_sel = 1'b0;
        branch_op = BR_NONE;
        jump      = JMP_NONE;
        mem_op    = 3'b010;   // 默认整字，方便波形观测
        mul_op    = 3'b000;
        halt      = 1'b0;

        case (opcode)
            // ---------------- I 型运算（9 条） ----------------
            7'b0010011: begin
                imm_sel   = IMM_I;
                alu_a_sel = A_RS1;
                alu_b_sel = 1'b1;
                wb_sel    = WB_ALU;
                case (funct3)
                    3'b000: begin reg_we = 1'b1; alu_op = ALU_ADD;  end // addi
                    3'b010: begin reg_we = 1'b1; alu_op = ALU_SLT;  end // slti
                    3'b011: begin reg_we = 1'b1; alu_op = ALU_SLTU; end // sltiu
                    3'b100: begin reg_we = 1'b1; alu_op = ALU_XOR;  end // xori
                    3'b110: begin reg_we = 1'b1; alu_op = ALU_OR;   end // ori
                    3'b111: begin reg_we = 1'b1; alu_op = ALU_AND;  end // andi
                    3'b001: begin
                        if (funct7 == 7'b0000000) begin
                            reg_we = 1'b1; alu_op = ALU_SLL;            // slli
                        end
                    end
                    3'b101: begin
                        if (funct7 == 7'b0000000) begin
                            reg_we = 1'b1; alu_op = ALU_SRL;            // srli
                        end else if (funct7 == 7'b0100000) begin
                            reg_we = 1'b1; alu_op = ALU_SRA;            // srai
                        end
                    end
                    default: reg_we = 1'b0;
                endcase
            end

            // ---------------- R 型运算（RV32I 10 条 + RV32M 8 条） ----------------
            7'b0110011: begin
                imm_sel   = IMM_I;
                alu_a_sel = A_RS1;
                alu_b_sel = 1'b0;
                if (funct7 == 7'b0000001) begin
                    // RV32M：mul/mulh/mulhsu/mulhu/div/divu/rem/remu
                    reg_we = 1'b1;
                    wb_sel = WB_MUL;
                    mul_op = funct3;
                end else begin
                    wb_sel = WB_ALU;
                    case (funct3)
                        3'b000: begin
                            if (funct7 == 7'b0000000) begin
                                reg_we = 1'b1; alu_op = ALU_ADD;            // add
                            end else if (funct7 == 7'b0100000) begin
                                reg_we = 1'b1; alu_op = ALU_SUB;            // sub
                            end
                        end
                        3'b001: if (funct7 == 7'b0000000) begin reg_we = 1'b1; alu_op = ALU_SLL;  end // sll
                        3'b010: if (funct7 == 7'b0000000) begin reg_we = 1'b1; alu_op = ALU_SLT;  end // slt
                        3'b011: if (funct7 == 7'b0000000) begin reg_we = 1'b1; alu_op = ALU_SLTU; end // sltu
                        3'b100: if (funct7 == 7'b0000000) begin reg_we = 1'b1; alu_op = ALU_XOR;  end // xor
                        3'b101: begin
                            if (funct7 == 7'b0000000) begin
                                reg_we = 1'b1; alu_op = ALU_SRL;            // srl
                            end else if (funct7 == 7'b0100000) begin
                                reg_we = 1'b1; alu_op = ALU_SRA;            // sra
                            end
                        end
                        3'b110: if (funct7 == 7'b0000000) begin reg_we = 1'b1; alu_op = ALU_OR;   end // or
                        3'b111: if (funct7 == 7'b0000000) begin reg_we = 1'b1; alu_op = ALU_AND;  end // and
                        default: reg_we = 1'b0;
                    endcase
                end
            end

            // ---------------- U 型：lui / auipc（2 条） ----------------
            7'b0110111: begin                                           // lui
                reg_we    = 1'b1;
                wb_sel    = WB_ALU;
                imm_sel   = IMM_U;
                alu_op    = ALU_ADD;
                alu_a_sel = A_ZERO;
                alu_b_sel = 1'b1;
            end
            7'b0010111: begin                                           // auipc
                reg_we    = 1'b1;
                wb_sel    = WB_ALU;
                imm_sel   = IMM_U;
                alu_op    = ALU_ADD;
                alu_a_sel = A_PC;
                alu_b_sel = 1'b1;
            end

            // ---------------- Load（5 条：lb/lh/lw/lbu/lhu） ----------------
            7'b0000011: begin
                if (funct3 == 3'b000 || funct3 == 3'b001 || funct3 == 3'b010 ||
                    funct3 == 3'b100 || funct3 == 3'b101) begin
                    reg_we    = 1'b1;
                    wb_sel    = WB_MEM;
                    imm_sel   = IMM_I;
                    alu_op    = ALU_ADD;
                    alu_a_sel = A_RS1;
                    alu_b_sel = 1'b1;
                    mem_op    = funct3;
                end
            end

            // ---------------- Store（3 条：sb/sh/sw） ----------------
            7'b0100011: begin
                if (funct3 == 3'b000 || funct3 == 3'b001 || funct3 == 3'b010) begin
                    mem_we    = 1'b1;
                    imm_sel   = IMM_S;
                    alu_op    = ALU_ADD;
                    alu_a_sel = A_RS1;
                    alu_b_sel = 1'b1;
                    mem_op    = funct3;
                end
            end

            // ---------------- Branch（6 条） ----------------
            7'b1100011: begin
                imm_sel   = IMM_B;
                alu_op    = ALU_ADD;
                alu_a_sel = A_PC;
                alu_b_sel = 1'b1;
                case (funct3)
                    3'b000: branch_op = BR_BEQ;
                    3'b001: branch_op = BR_BNE;
                    3'b100: branch_op = BR_BLT;
                    3'b101: branch_op = BR_BGE;
                    3'b110: branch_op = BR_BLTU;
                    3'b111: branch_op = BR_BGEU;
                    default: branch_op = BR_NONE;
                endcase
            end

            // ---------------- Jump（2 条：jal / jalr） ----------------
            7'b1101111: begin                                           // jal
                reg_we    = 1'b1;
                wb_sel    = WB_PC4;
                imm_sel   = IMM_J;
                alu_op    = ALU_ADD;
                alu_a_sel = A_PC;
                alu_b_sel = 1'b1;
                jump      = JMP_JAL;
            end
            7'b1100111: begin                                           // jalr
                if (funct3 == 3'b000) begin
                    reg_we    = 1'b1;
                    wb_sel    = WB_PC4;
                    imm_sel   = IMM_I;
                    alu_op    = ALU_ADD;
                    alu_a_sel = A_RS1;
                    alu_b_sel = 1'b1;
                    jump      = JMP_JALR;
                end
            end

            // ---------------- Fence（1 条，单周期作 nop） ----------------
            7'b0001111: begin
                // 安全默认即 nop
            end

            // ---------------- System（2 条：ecall / ebreak 停机） ----------------
            7'b1110011: begin
                if (funct3 == 3'b000 && instr[19:15] == 5'd0 && instr[11:7] == 5'd0 &&
                    (instr[31:20] == 12'h000 || instr[31:20] == 12'h001)) begin
                    halt = 1'b1;
                end
            end

            default: ;
        endcase
    end

endmodule
