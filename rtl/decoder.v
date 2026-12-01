//==========================================================
// 文件名  : decoder.v
// 模块名  : decoder
// 功能    : 10 条指令的主译码器，直接输出 8 个控制信号
// 作者    : 员工四（独立全流程）
// 日期    : 2026-12-01
// 接口版本: v1.0（docs/interface.md §2.3）
// 说明    : 真值表在 docs/research_notes.md 表 3。默认先给安全值
//           （不写寄存器、不写内存、不跳），再按 opcode 覆盖，
//           非法指令自然落回安全值，不会推断锁存器。
//           beq/bne/jal 的 alu_op=000、alu_b_sel=1 是硬要求，不是「不关心」。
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

    // 字段别名，只为本文件可读，不改变端口
    wire [6:0] opcode = instr[6:0];
    wire [2:0] funct3 = instr[14:12];
    wire [6:0] funct7 = instr[31:25];

    always @(*) begin
        // ---------------- 默认：安全值 ----------------
        reg_we    = 1'b0;
        mem_we    = 1'b0;
        wb_sel    = 2'b00;
        imm_sel   = 2'b00;
        alu_op    = 3'b000;
        alu_b_sel = 1'b0;
        branch_op = 2'b00;
        jump      = 1'b0;

        case (opcode)
            // ---------------- I 型：addi ----------------
            7'b0010011: begin
                if (funct3 == 3'b000) begin
                    reg_we    = 1'b1;
                    wb_sel    = 2'b00;
                    imm_sel   = 2'b00;
                    alu_op    = 3'b000;
                    alu_b_sel = 1'b1;
                end
            end

            // ---------------- R 型：add / sub / and / or ----------------
            7'b0110011: begin
                reg_we    = 1'b1;
                wb_sel    = 2'b00;
                imm_sel   = 2'b00;      // 安全值，B 口不选立即数
                alu_b_sel = 1'b0;
                case (funct3)
                    3'b000: begin
                        if (funct7 == 7'b0100000) begin
                            alu_op = 3'b001;    // sub
                        end else if (funct7 == 7'b0000000) begin
                            alu_op = 3'b000;    // add
                        end else begin
                            reg_we = 1'b0;      // 非法 funct7
                            alu_op = 3'b000;
                        end
                    end
                    3'b111: alu_op = 3'b010;    // and
                    3'b110: alu_op = 3'b011;    // or
                    default: begin
                        reg_we = 1'b0;
                        alu_op = 3'b000;
                    end
                endcase
            end

            // ---------------- I 型：lw ----------------
            7'b0000011: begin
                if (funct3 == 3'b010) begin
                    reg_we    = 1'b1;
                    wb_sel    = 2'b01;
                    imm_sel   = 2'b00;
                    alu_op    = 3'b000;
                    alu_b_sel = 1'b1;
                end
            end

            // ---------------- S 型：sw ----------------
            7'b0100011: begin
                if (funct3 == 3'b010) begin
                    mem_we    = 1'b1;
                    wb_sel    = 2'b00;      // 安全值，reg_we=0 写不进去
                    imm_sel   = 2'b01;
                    alu_op    = 3'b000;
                    alu_b_sel = 1'b1;
                end
            end

            // ---------------- B 型：beq / bne ----------------
            7'b1100011: begin
                imm_sel   = 2'b10;
                alu_op    = 3'b000;         // 目标地址 = pc + imm
                alu_b_sel = 1'b1;
                case (funct3)
                    3'b000: branch_op = 2'b01;  // beq
                    3'b001: branch_op = 2'b10;  // bne
                    default: branch_op = 2'b00; // 非法分支按不跳
                endcase
            end

            // ---------------- J 型：jal ----------------
            7'b1101111: begin
                reg_we    = 1'b1;
                wb_sel    = 2'b10;          // 写回 PC+4
                imm_sel   = 2'b11;
                alu_op    = 3'b000;         // 目标地址 = pc + imm
                alu_b_sel = 1'b1;
                jump      = 1'b1;
            end

            // ---------------- 其他：保持安全值 ----------------
            default: begin
                reg_we    = 1'b0;
                mem_we    = 1'b0;
                wb_sel    = 2'b00;
                imm_sel   = 2'b00;
                alu_op    = 3'b000;
                alu_b_sel = 1'b0;
                branch_op = 2'b00;
                jump      = 1'b0;
            end
        endcase
    end

endmodule
