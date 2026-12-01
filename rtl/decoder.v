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
//
//----------------------------------------------------------
// 控制信号真值表（本设计的「一句话规格」，答辩可直接照着讲）
//
//   指令   opcode    reg_we mem_we wb_sel imm_sel alu_op alu_b_sel branch_op jump
//   add    0110011     1      0      00     00     000      0        00       0
//   sub    0110011     1      0      00     00     001      0        00       0
//   and    0110011     1      0      00     00     010      0        00       0
//   or     0110011     1      0      00     00     011      0        00       0
//   addi   0010011     1      0      00     00     000      1        00       0
//   lw     0000011     1      0      01     00     000      1        00       0
//   sw     0100011     0      1      00     01     000      1        00       0
//   beq    1100011     0      0      --     10     000      1        01       0
//   bne    1100011     0      0      --     10     000      1        10       0
//   jal    1101111     1      0      10     11     000      1        00       1
//
// 三条读法（对应 docs/interface.md §3.1~§3.4）：
//   reg_we    ：这条指令要不要写寄存器堆（sw / beq / bne 不写）
//   mem_we    ：要不要写数据存储器（十条里只有 sw 是 1）
//   wb_sel    ：00 取 ALU 结果 / 01 取内存读出 / 10 取 PC+4（只有 jal 用 10）
//   imm_sel   ：00 I 型 / 01 S 型 / 10 B 型 / 11 J 型
//   alu_op    ：000 加 / 001 减 / 010 与 / 011 或
//   alu_b_sel ：0 取 rs2 / 1 取立即数
//   branch_op ：00 不分支 / 01 beq / 10 bne
//   jump      ：1 表示无条件跳（只有 jal）
//
// 注意 wb_sel 里的「10」是十条指令里唯一必须存在的编码：
// jal 要写回 PC+4，而 ALU 那一路算出来的是跳转目标，两个数不在一根线上，
// 只能用 wb_sel 去选。所以 wb_sel 至少 2 位——这是架构决定的硬约束。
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
