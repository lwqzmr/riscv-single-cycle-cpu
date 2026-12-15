//==========================================================
// 文件名  : decoder.v
// 模块名  : decoder
// 功能    : 主译码器，把 32 位指令译成 8 个控制信号（纯组合）
// 作者    : 刘濮源（03）
// 日期    : 2026-12-14
// 接口版本: v1.0（docs/interface.md §2.3，端口逐字照抄）
// 说明    : 无时钟、无复位。
//           做法是把 opcode + funct3 + funct7 拼成 17 位匹配键，
//           用一次平铺的 casez 查表；funct3 / funct7 用不到的指令
//           在对应位上写 ? 通配。表里查不到的编码（非法指令）
//           自然落回安全值，不需要额外的错误分支。
//           安全值 = 不写寄存器、不写内存、不跳、ALU 做加法。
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

    // ---------------- opcode 编码（RISC-V 官方） ----------------
    localparam [6:0] OPC_R     = 7'b0110011;   // add / sub / and / or
    localparam [6:0] OPC_ADDI  = 7'b0010011;   // addi
    localparam [6:0] OPC_LOAD  = 7'b0000011;   // lw
    localparam [6:0] OPC_STORE = 7'b0100011;   // sw
    localparam [6:0] OPC_BRANCH= 7'b1100011;   // beq / bne
    localparam [6:0] OPC_JAL   = 7'b1101111;   // jal

    // ---------------- wb_sel（写回三选一） ----------------
    localparam [1:0] WB_ALU = 2'b00;           // ALU 结果
    localparam [1:0] WB_MEM = 2'b01;           // 存储器读出
    localparam [1:0] WB_PC4 = 2'b10;           // PC + 4

    // ---------------- imm_sel（立即数格式） ----------------
    localparam [1:0] IMM_I = 2'b00;
    localparam [1:0] IMM_S = 2'b01;
    localparam [1:0] IMM_B = 2'b10;
    localparam [1:0] IMM_J = 2'b11;

    // ---------------- alu_op（运算码） ----------------
    localparam [2:0] ALU_ADD = 3'b000;
    localparam [2:0] ALU_SUB = 3'b001;
    localparam [2:0] ALU_AND = 3'b010;
    localparam [2:0] ALU_OR  = 3'b011;

    // ---------------- branch_op（分支类型） ----------------
    localparam [1:0] BR_NONE = 2'b00;
    localparam [1:0] BR_EQ   = 2'b01;
    localparam [1:0] BR_NE   = 2'b10;

    // 匹配键：{opcode[6:0], funct3[14:12], funct7[31:25]}
    wire [16:0] key = {instr[6:0], instr[14:12], instr[31:25]};

    always @(*) begin
        // 先铺满安全值，保证每个输出在所有分支上都已赋值（不推锁存器）
        reg_we    = 1'b0;
        mem_we    = 1'b0;
        wb_sel    = WB_ALU;
        imm_sel   = IMM_I;
        alu_op    = ALU_ADD;
        alu_b_sel = 1'b0;
        branch_op = BR_NONE;
        jump      = 1'b0;

        casez (key)
            // ---- R 型：靠 funct3 分 and/or，靠 funct7 分 add/sub ----
            {OPC_R, 3'b000, 7'b0000000}: begin
                reg_we    = 1'b1;
                alu_op    = ALU_ADD;
            end
            {OPC_R, 3'b000, 7'b0100000}: begin
                reg_we    = 1'b1;
                alu_op    = ALU_SUB;
            end
            {OPC_R, 3'b111, 7'b???????}: begin
                reg_we    = 1'b1;
                alu_op    = ALU_AND;
            end
            {OPC_R, 3'b110, 7'b???????}: begin
                reg_we    = 1'b1;
                alu_op    = ALU_OR;
            end

            // ---- I 型：addi ----
            {OPC_ADDI, 3'b000, 7'b???????}: begin
                reg_we    = 1'b1;
                wb_sel    = WB_ALU;
                imm_sel   = IMM_I;
                alu_op    = ALU_ADD;
                alu_b_sel = 1'b1;
            end

            // ---- I 型：lw ----
            {OPC_LOAD, 3'b010, 7'b???????}: begin
                reg_we    = 1'b1;
                wb_sel    = WB_MEM;
                imm_sel   = IMM_I;
                alu_op    = ALU_ADD;
                alu_b_sel = 1'b1;
            end

            // ---- S 型：sw（只写内存，不写寄存器堆） ----
            {OPC_STORE, 3'b010, 7'b???????}: begin
                mem_we    = 1'b1;
                imm_sel   = IMM_S;
                alu_op    = ALU_ADD;
                alu_b_sel = 1'b1;
            end

            // ---- B 型：beq / bne（目标地址要用 ALU 算 pc+imm） ----
            {OPC_BRANCH, 3'b000, 7'b???????}: begin
                imm_sel   = IMM_B;
                alu_op    = ALU_ADD;
                alu_b_sel = 1'b1;
                branch_op = BR_EQ;
            end
            {OPC_BRANCH, 3'b001, 7'b???????}: begin
                imm_sel   = IMM_B;
                alu_op    = ALU_ADD;
                alu_b_sel = 1'b1;
                branch_op = BR_NE;
            end

            // ---- J 型：jal（写回 PC+4，funct3/funct7 无意义） ----
            {OPC_JAL, 3'b???, 7'b???????}: begin
                reg_we    = 1'b1;
                wb_sel    = WB_PC4;
                imm_sel   = IMM_J;
                alu_op    = ALU_ADD;
                alu_b_sel = 1'b1;
                jump      = 1'b1;
            end

            // ---- 其他：保持安全值 ----
            default: begin
            end
        endcase
    end

endmodule
