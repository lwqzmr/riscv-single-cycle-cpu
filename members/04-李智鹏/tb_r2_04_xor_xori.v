//==========================================================
// 文件名  : tb_r2_04_xor_xori.v
// 功能    : 第二轮自检 04 李智鹏 —— 整机验证 xor / xori
// 作者    : 李智鹏（04）
// 日期    : 2026-12-19
// 底座    : v2.1 完整 RV32IM（48 条），直接例化 cpu_top
//
// 测什么（任务书要求的两个必测边界 + 若干补充）：
//   B1  xori x2, x0, -1      -> 0xFFFF_FFFF   I 型 -1 必须符号扩展到全 32 位
//   B2  xor  x3, x2, x2      -> 0x0000_0000   x ^ x == 0 归零性质
//   B3  0xAAAA_5555 交替位    -> xori -1 得 0x5555_AAAA；两者 xor 得 0xFFFF_FFFF
//   B4  xor  x0, ...         -> 写 x0 必须被丢弃，x0 恒 0
//   B5  xori x12, x0, 0x7FF  -> 最大正立即数 0x7FF 零扩展（不是 0xFFFF_F7FF）
//   B6  xori x0, x5, -1      -> 写 x0 被忽略（reg_we 仍为 1，regfile 层丢弃）
//
// 除了看最终寄存器，还在 pc=0x04/0x08 两个拍上直接抓 decoder 控制信号
// （alu_op/imm_sel/alu_b_sel/... 与 alu_b 操作数），给「全通路判读卡」留实测。
//
// 运行：iverilog -g2001 -o out.vvp rtl/*.v members/04-李智鹏/tb_r2_04_xor_xori.v && vvp out.vvp
// 期望：=== tb_r2_04_xor_xori PASS: 0 error ===
//==========================================================
`timescale 1ns / 1ps

module tb_r2_04_xor_xori;

    reg         clk, rst_n;
    wire [31:0] pc, instr, alu_y, mem_addr, mem_wdata, mem_rdata;
    wire        mem_we;
    integer     errors;
    integer     idx;

    // 控制信号探针命中次数（保证真的走到了那两个拍，不是空过）
    integer     probe_xori;   // pc=0x04 xori x2,x0,-1
    integer     probe_xor;    // pc=0x08 xor  x3,x2,x2
    integer     probe_x0;     // pc=0x38 xori x0,x5,-1
    integer     probe_halt;   // pc=0x44 ebreak

    cpu_top u_cpu (
        .clk       (clk),
        .rst_n     (rst_n),
        .pc        (pc),
        .instr     (instr),
        .alu_y     (alu_y),
        .mem_we    (mem_we),
        .mem_addr  (mem_addr),
        .mem_wdata (mem_wdata),
        .mem_rdata (mem_rdata)
    );

    initial clk = 1'b0;
    always #5 clk = ~clk;

    // ---------------- 编码函数 ----------------
    function [31:0] enc_r;
        input [6:0] f7; input [4:0] rs2, rs1; input [2:0] f3; input [4:0] rd;
        enc_r = {f7, rs2, rs1, f3, rd, 7'b0110011};
    endfunction

    function [31:0] enc_i;
        input [11:0] imm; input [4:0] rs1; input [2:0] f3; input [4:0] rd; input [6:0] op;
        enc_i = {imm, rs1, f3, rd, op};
    endfunction

    function [31:0] enc_u;
        input [19:0] imm20; input [4:0] rd; input [6:0] op;
        enc_u = {imm20, rd, op};
    endfunction

    task fail;
        input [255:0] msg;
        begin
            $display("FAIL: %0s", msg);
            errors = errors + 1;
        end
    endtask

    task chk_reg;
        input [4:0]   r;
        input [31:0]  exp;
        input [127:0] tag;
        begin
            if (u_cpu.u_regfile.regs[r] !== exp) begin
                $display("FAIL [%0s]: x%0d=0x%08h exp=0x%08h",
                         tag, r, u_cpu.u_regfile.regs[r], exp);
                errors = errors + 1;
            end
        end
    endtask

    // ---------------- 控制信号探针 ----------------
    // 每个上升沿采样该拍 pc 对应的组合控制信号（与指令同拍，不是写回之后）
    always @(posedge clk) begin
        if (rst_n) begin
            // ---- 拍 A: pc=0x04  xori x2, x0, -1 ----
            if (pc == 32'h0000_0004) begin
                probe_xori = probe_xori + 1;
                if (instr   !== 32'hFFF0_4113) fail("A.instr  != 0xFFF04113 (xori x2,x0,-1)");
                if (u_cpu.alu_op  !== 4'b0100)  fail("A.alu_op  != ALU_XOR(0100)");
                if (u_cpu.imm_sel !== 3'b000)   fail("A.imm_sel != IMM_I(000)");
                if (u_cpu.alu_b_sel !== 1'b1)   fail("A.alu_b_sel != 1 (第二操作数取 imm)");
                if (u_cpu.alu_a_sel !== 2'b00)  fail("A.alu_a_sel != A_RS1(00)");
                if (u_cpu.wb_sel  !== 2'b00)    fail("A.wb_sel  != WB_ALU(00)");
                if (u_cpu.reg_we  !== 1'b1)     fail("A.reg_we  != 1");
                if (mem_we  !== 1'b0)     fail("A.mem_we  != 0");
                if (u_cpu.branch_op !== 3'b000) fail("A.branch_op != BR_NONE(000)");
                if (u_cpu.jump    !== 2'b00)    fail("A.jump    != JMP_NONE(00)");
                if (u_cpu.imm     !== 32'hFFFF_FFFF) fail("A.imm != 0xFFFFFFFF (-1 符号扩展)");
                if (u_cpu.alu_b   !== 32'hFFFF_FFFF) fail("A.alu_b != 0xFFFFFFFF");
                if (alu_y   !== 32'hFFFF_FFFF) fail("A.alu_y != 0xFFFFFFFF (0 ^ -1)");
            end
            // ---- 拍 B: pc=0x08  xor x3, x2, x2 ----
            if (pc == 32'h0000_0008) begin
                probe_xor = probe_xor + 1;
                if (instr   !== 32'h0021_41B3) fail("B.instr  != 0x002141B3 (xor x3,x2,x2)");
                if (u_cpu.alu_op  !== 4'b0100)  fail("B.alu_op  != ALU_XOR(0100)");
                if (u_cpu.alu_b_sel !== 1'b0)   fail("B.alu_b_sel != 0 (第二操作数取 rs2)");
                if (u_cpu.alu_a_sel !== 2'b00)  fail("B.alu_a_sel != A_RS1(00)");
                if (u_cpu.wb_sel  !== 2'b00)    fail("B.wb_sel  != WB_ALU(00)");
                if (u_cpu.reg_we  !== 1'b1)     fail("B.reg_we  != 1");
                if (u_cpu.alu_a   !== 32'hFFFF_FFFF) fail("B.alu_a != 0xFFFFFFFF (rs1=x2)");
                if (u_cpu.alu_b   !== 32'hFFFF_FFFF) fail("B.alu_b != 0xFFFFFFFF (rs2=x2)");
                if (alu_y   !== 32'h0000_0000) fail("B.alu_y != 0 (x^x)");
            end
            // ---- 拍 C: pc=0x38  xori x0, x5, -1 （写 x0 应被 regfile 丢弃）----
            if (pc == 32'h0000_0038) begin
                probe_x0 = probe_x0 + 1;
                if (u_cpu.reg_we  !== 1'b1)  fail("C.reg_we  != 1 (decoder 仍应允许写)");
                if (u_cpu.alu_op  !== 4'b0100) fail("C.alu_op != ALU_XOR(0100)");
                if (alu_y   !== 32'h5555_AAAA) fail("C.alu_y != 0x5555AAAA (x5 取反)");
            end
            // ---- 拍 D: pc=0x44  ebreak （停机后 pc 应定格在此）----
            if (pc == 32'h0000_0044) probe_halt = probe_halt + 1;
        end
    end

    // ---------------- 主流程 ----------------
    initial begin
        errors = 0; idx = 0;
        probe_xori = 0; probe_xor = 0; probe_x0 = 0; probe_halt = 0;

        // 0x00: addi x1, x0, -1      -> x1 = 0xFFFF_FFFF（给 xori 当输入）
        u_cpu.u_imem.mem[idx] = enc_i(12'hFFF, 5'd0, 3'b000, 5'd1, 7'b0010011); idx = idx + 1;
        // 0x04: xori x2, x0, -1      -> B1: -1 符号扩展，取反 0 得全 1
        u_cpu.u_imem.mem[idx] = enc_i(12'hFFF, 5'd0, 3'b100, 5'd2, 7'b0010011); idx = idx + 1;
        // 0x08: xor  x3, x2, x2      -> B2: x ^ x == 0
        u_cpu.u_imem.mem[idx] = enc_r(7'b0000000, 5'd2, 5'd2, 3'b100, 5'd3);   idx = idx + 1;
        // 0x0C: xori x4, x1, -1      -> 取反 0xFFFF_FFFF 得 0
        u_cpu.u_imem.mem[idx] = enc_i(12'hFFF, 5'd1, 3'b100, 5'd4, 7'b0010011); idx = idx + 1;
        // 0x10: lui  x5, 0xAAAA5     -> x5 = 0xAAAA_5000
        u_cpu.u_imem.mem[idx] = enc_u(20'hAAAA5, 5'd5, 7'b0110111);             idx = idx + 1;
        // 0x14: addi x5, x5, 0x555   -> x5 = 0xAAAA_5555（交替位）
        u_cpu.u_imem.mem[idx] = enc_i(12'h555, 5'd5, 3'b000, 5'd5, 7'b0010011); idx = idx + 1;
        // 0x18: xori x6, x5, -1      -> B3: 0x5555_AAAA（交替位取反）
        u_cpu.u_imem.mem[idx] = enc_i(12'hFFF, 5'd5, 3'b100, 5'd6, 7'b0010011); idx = idx + 1;
        // 0x1C: xor  x7, x5, x6      -> 交替位与其反码 xor = 全 1
        u_cpu.u_imem.mem[idx] = enc_r(7'b0000000, 5'd6, 5'd5, 3'b100, 5'd7);   idx = idx + 1;
        // 0x20: xor  x8, x5, x5      -> x ^ x == 0（再测一次，非对称源）
        u_cpu.u_imem.mem[idx] = enc_r(7'b0000000, 5'd5, 5'd5, 3'b100, 5'd8);   idx = idx + 1;
        // 0x24: xor  x9, x5, x0      -> x ^ 0 == x（恒等）
        u_cpu.u_imem.mem[idx] = enc_r(7'b0000000, 5'd0, 5'd5, 3'b100, 5'd9);   idx = idx + 1;
        // 0x28: xori x10, x5, 0x555  -> 正立即数零扩展：0xAAAA_5555 ^ 0x555 = 0xAAAA_5000
        u_cpu.u_imem.mem[idx] = enc_i(12'h555, 5'd5, 3'b100, 5'd10, 7'b0010011); idx = idx + 1;
        // 0x2C: xor  x11, x0, x0     -> 0 ^ 0 == 0
        u_cpu.u_imem.mem[idx] = enc_r(7'b0000000, 5'd0, 5'd0, 3'b100, 5'd11);  idx = idx + 1;
        // 0x30: xori x12, x0, 0x7FF  -> B5: 最大正立即数，应得 0x0000_07FF（不是符号扩展的 0xFFFF_F7FF）
        u_cpu.u_imem.mem[idx] = enc_i(12'h7FF, 5'd0, 3'b100, 5'd12, 7'b0010011); idx = idx + 1;
        // 0x34: xori x13, x6, 1      -> 0x5555_AAAA ^ 1 = 0x5555_AAAB
        u_cpu.u_imem.mem[idx] = enc_i(12'h001, 5'd6, 3'b100, 5'd13, 7'b0010011); idx = idx + 1;
        // 0x38: xori x0, x5, -1      -> B6: 写 x0 必须被丢弃（reg_we=1 但 regs[0] 不变）
        u_cpu.u_imem.mem[idx] = enc_i(12'hFFF, 5'd5, 3'b100, 5'd0, 7'b0010011);  idx = idx + 1;
        // 0x3C: xor  x0, x5, x6      -> B4: 写 x0 必须被丢弃
        u_cpu.u_imem.mem[idx] = enc_r(7'b0000000, 5'd6, 5'd5, 3'b100, 5'd0);   idx = idx + 1;
        // 0x40: xor  x14, x1, x12    -> 0xFFFF_FFFF ^ 0x0000_07FF = 0xFFFF_F800
        u_cpu.u_imem.mem[idx] = enc_r(7'b0000000, 5'd12, 5'd1, 3'b100, 5'd14); idx = idx + 1;
        // 0x44: ebreak 停机
        u_cpu.u_imem.mem[idx] = 32'h0010_0073; idx = idx + 1;
        // 0x48: addi x16, x0, 99（停机后不应执行）
        u_cpu.u_imem.mem[idx] = enc_i(12'h063, 5'd0, 3'b000, 5'd16, 7'b0010011); idx = idx + 1;

        rst_n = 1'b0;
        #22;
        rst_n = 1'b1;

        repeat (30) @(posedge clk);
        #1;

        // ---- 探针命中 ----
        if (probe_xori !== 1) fail("probe_xori: pc=0x04 没命中一次");
        if (probe_xor  !== 1) fail("probe_xor : pc=0x08 没命中一次");
        if (probe_x0   !== 1) fail("probe_x0  : pc=0x38 没命中一次");

        // ---- 边界用例 ----
        chk_reg(5'd2,  32'hFFFF_FFFF, "B1_xori_-1_allones");
        chk_reg(5'd3,  32'h0000_0000, "B2_xor_self_zero");
        chk_reg(5'd4,  32'h0000_0000, "xori_neg_of_-1");
        chk_reg(5'd5,  32'hAAAA_5555, "alt_pattern_load");
        chk_reg(5'd6,  32'h5555_AAAA, "B3_xori_-1_alt_flip");
        chk_reg(5'd7,  32'hFFFF_FFFF, "xor_alt_with_inv");
        chk_reg(5'd8,  32'h0000_0000, "xor_x_x_zero");
        chk_reg(5'd9,  32'hAAAA_5555, "xor_x_0_identity");
        chk_reg(5'd10, 32'hAAAA_5000, "xori_pos_imm_zero_ext");
        chk_reg(5'd11, 32'h0000_0000, "xor_0_0");
        chk_reg(5'd12, 32'h0000_07FF, "B5_xori_0x7FF");
        chk_reg(5'd13, 32'h5555_AAAB, "xori_alt_lsb1");
        chk_reg(5'd1,  32'hFFFF_FFFF, "addi_-1");
        chk_reg(5'd14, 32'hFFFF_F800, "xor_ones_with_0x7FF");
        // ---- x0 保护 ----
        chk_reg(5'd0,  32'h0000_0000, "B4_x0_must_zero");
        chk_reg(5'd16, 32'h0000_0000, "B6_after_ebreak_not_exec");

        // ---- 停机位置 ----
        if (pc !== 32'h0000_0044) begin
            $display("FAIL [halt_pc]: pc=0x%08h exp=0x00000044", pc);
            errors = errors + 1;
        end

        $display("probe: xori@0x04=%0d  xor@0x08=%0d  x0@0x38=%0d", probe_xori, probe_xor, probe_x0);

        if (errors == 0)
            $display("=== tb_r2_04_xor_xori PASS: 0 error ===");
        else
            $display("=== tb_r2_04_xor_xori FAIL: %0d error ===", errors);
        $finish;
    end
endmodule
