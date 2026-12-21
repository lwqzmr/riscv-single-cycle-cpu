//==========================================================
// 文件名  : tb_r2_03_ori_andi.v
// 模块名  : tb_r2_03_ori_andi
// 功能    : 第二轮 03 号任务 —— ori / andi 端到端自检整机测试台
//           直接例化 cpu_top（v2.1 底座），19 个寄存器用例 + 5 个控制信号检查
// 作者    : 刘濮源（03）
// 日期    : 2026-12-21
// 运行    : xvlog rtl/*.v members/03-刘濮源/tb_r2_03_ori_andi.v
//           xelab tb_r2_03_ori_andi -s sim
//           xsim sim -R
//==========================================================
`timescale 1ns / 1ps

module tb_r2_03_ori_andi;

    reg         clk;
    reg         rst_n;

    wire [31:0] pc;
    wire [31:0] instr;
    wire [31:0] alu_y;
    wire        mem_we;
    wire [31:0] mem_addr;
    wire [31:0] mem_wdata;
    wire [31:0] mem_rdata;

    integer errors;
    integer checks;
    integer idx;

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

    // ---------------- 指令编码辅助函数 ----------------
    function [31:0] enc_i;
        input [11:0] imm;
        input [4:0]  rs1;
        input [2:0]  f3;
        input [4:0]  rd;
        input [6:0]  op;
        begin
            enc_i = {imm, rs1, f3, rd, op};
        end
    endfunction

    function [31:0] enc_r;
        input [6:0] f7;
        input [4:0] rs2;
        input [4:0] rs1;
        input [2:0] f3;
        input [4:0] rd;
        begin
            enc_r = {f7, rs2, rs1, f3, rd, 7'b0110011};
        end
    endfunction

    function [31:0] enc_u;
        input [19:0] imm20;
        input [4:0]  rd;
        input [6:0]  op;
        begin
            enc_u = {imm20, rd, op};
        end
    endfunction

    // ---------------- 检查任务 ----------------
    task chk_reg;
        input [4:0]   r;
        input [31:0]  exp;
        input [127:0] tag;
        begin
            checks = checks + 1;
            if (u_cpu.u_regfile.regs[r] !== exp) begin
                $display("FAIL [%0s]: x%0d=0x%08h exp=0x%08h", tag, r,
                         u_cpu.u_regfile.regs[r], exp);
                errors = errors + 1;
            end else begin
                $display("PASS [%0s]: x%0d=0x%08h", tag, r, u_cpu.u_regfile.regs[r]);
            end
        end
    endtask

    // 等到 pc 停在目标地址（negedge 时组合信号已稳定），用于偷看 decoder 输出
    task wait_pc;
        input [31:0] target;
        integer guard;
        begin
            guard = 0;
            while ((pc !== target) && (guard < 200)) begin
                @(negedge clk);
                guard = guard + 1;
            end
            if (pc !== target) begin
                $display("FAIL [wait_pc]: pc=0x%08h 等不到 0x%08h", pc, target);
                errors = errors + 1;
            end
        end
    endtask

    // 在指令处于 pc 指向的那一拍，检查 decoder 的 5 个关键控制信号
    task chk_ctrl;
        input [127:0] tag;
        input [3:0]   e_alu_op;
        input         e_alu_b_sel;
        input [2:0]   e_imm_sel;
        input         e_reg_we;
        input [1:0]   e_wb_sel;
        begin
            checks = checks + 1;
            if ((u_cpu.u_decoder.alu_op    !== e_alu_op)    ||
                (u_cpu.u_decoder.alu_b_sel !== e_alu_b_sel) ||
                (u_cpu.u_decoder.imm_sel   !== e_imm_sel)   ||
                (u_cpu.u_decoder.reg_we    !== e_reg_we)    ||
                (u_cpu.u_decoder.wb_sel    !== e_wb_sel)) begin
                $display("FAIL [%0s] @pc=0x%08h: alu_op=%b alu_b_sel=%b imm_sel=%b reg_we=%b wb_sel=%b",
                         tag, pc, u_cpu.u_decoder.alu_op, u_cpu.u_decoder.alu_b_sel,
                         u_cpu.u_decoder.imm_sel, u_cpu.u_decoder.reg_we, u_cpu.u_decoder.wb_sel);
                $display("     期望: alu_op=%b alu_b_sel=%b imm_sel=%b reg_we=%b wb_sel=%b",
                         e_alu_op, e_alu_b_sel, e_imm_sel, e_reg_we, e_wb_sel);
                errors = errors + 1;
            end else begin
                $display("PASS [%0s] @pc=0x%08h: alu_op=%b alu_b_sel=%b imm_sel=%b reg_we=%b wb_sel=%b",
                         tag, pc, u_cpu.u_decoder.alu_op, u_cpu.u_decoder.alu_b_sel,
                         u_cpu.u_decoder.imm_sel, u_cpu.u_decoder.reg_we, u_cpu.u_decoder.wb_sel);
            end
        end
    endtask

    initial begin
        errors = 0;
        checks = 0;
        idx    = 0;

        rst_n = 1'b0;
        #1;

        // ---------------- 准备源操作数 ----------------
        // 0x00: addi x1, x0, -1        -> x1 = 0xFFFF_FFFF
        u_cpu.u_imem.mem[idx] = enc_i(12'hFFF, 5'd0, 3'b000, 5'd1, 7'b0010011); idx = idx + 1;
        // 0x04: lui  x2, 0x80000       -> x2 = 0x8000_0000
        u_cpu.u_imem.mem[idx] = enc_u(20'h80000, 5'd2, 7'b0110111); idx = idx + 1;
        // 0x08: addi x3, x2, 1         -> x3 = 0x8000_0001
        u_cpu.u_imem.mem[idx] = enc_i(12'h001, 5'd2, 3'b000, 5'd3, 7'b0010011); idx = idx + 1;
        // 0x0C: addi x4, x0, 0x0F0     -> x4 = 0x0000_00F0
        u_cpu.u_imem.mem[idx] = enc_i(12'h0F0, 5'd0, 3'b000, 5'd4, 7'b0010011); idx = idx + 1;

        // ---------------- 边界 A：负立即数（imm[11]=1，符号扩展成 32 位） ----------------
        // 0x10: ori  x5, x0, -1        -> 0 | 0xFFFF_FFFF = 0xFFFF_FFFF
        u_cpu.u_imem.mem[idx] = enc_i(12'hFFF, 5'd0, 3'b110, 5'd5, 7'b0010011); idx = idx + 1;
        // 0x14: andi x6, x1, -2        -> 0xFFFF_FFFF & 0xFFFF_FFFE = 0xFFFF_FFFE
        u_cpu.u_imem.mem[idx] = enc_i(12'hFFE, 5'd1, 3'b111, 5'd6, 7'b0010011); idx = idx + 1;
        // 0x18: ori  x7, x0, -2048     -> 0 | 0xFFFF_F800 = 0xFFFF_F800（imm=0x800 极值）
        u_cpu.u_imem.mem[idx] = enc_i(12'h800, 5'd0, 3'b110, 5'd7, 7'b0010011); idx = idx + 1;
        // 0x1C: andi x8, x3, 0x7FF     -> 0x8000_0001 & 0x0000_07FF = 0x0000_0001（正立即数对照）
        u_cpu.u_imem.mem[idx] = enc_i(12'h7FF, 5'd3, 3'b111, 5'd8, 7'b0010011); idx = idx + 1;

        // ---------------- 常规 ori / andi ----------------
        // 0x20: ori  x9, x4, 0x70F     -> 0x0000_00F0 | 0x0000_070F = 0x0000_07FF
        u_cpu.u_imem.mem[idx] = enc_i(12'h70F, 5'd4, 3'b110, 5'd9, 7'b0010011); idx = idx + 1;
        // 0x24: andi x10, x1, 0x0FF    -> 0xFFFF_FFFF & 0x0000_00FF = 0x0000_00FF
        u_cpu.u_imem.mem[idx] = enc_i(12'h0FF, 5'd1, 3'b111, 5'd10, 7'b0010011); idx = idx + 1;
        // 0x28: ori  x11, x1, 0x0F0    -> 0xFFFF_FFFF（全 1 或任何数仍全 1）
        u_cpu.u_imem.mem[idx] = enc_i(12'h0F0, 5'd1, 3'b110, 5'd11, 7'b0010011); idx = idx + 1;
        // 0x2C: andi x12, x4, 0x0F0    -> 0x0000_00F0
        u_cpu.u_imem.mem[idx] = enc_i(12'h0F0, 5'd4, 3'b111, 5'd12, 7'b0010011); idx = idx + 1;

        // ---------------- 边界 B：rd = x0，写回被丢弃 ----------------
        // 0x30: ori  x0, x1, -1        -> decoder 仍 reg_we=1，x0 必须保持 0
        u_cpu.u_imem.mem[idx] = enc_i(12'hFFF, 5'd1, 3'b110, 5'd0, 7'b0010011); idx = idx + 1;
        // 0x34: andi x0, x1, 0x0FF     -> 同上
        u_cpu.u_imem.mem[idx] = enc_i(12'h0FF, 5'd1, 3'b111, 5'd0, 7'b0010011); idx = idx + 1;

        // ---------------- 对照：R 型 or / and（只差 alu_b_sel） ----------------
        // 0x38: or  x13, x1, x4        -> 0xFFFF_FFFF | 0x0000_00F0 = 0xFFFF_FFFF
        u_cpu.u_imem.mem[idx] = enc_r(7'b0000000, 5'd4, 5'd1, 3'b110, 5'd13); idx = idx + 1;
        // 0x3C: and x14, x3, x1        -> 0x8000_0001 & 0xFFFF_FFFF = 0x8000_0001
        u_cpu.u_imem.mem[idx] = enc_r(7'b0000000, 5'd1, 5'd3, 3'b111, 5'd14); idx = idx + 1;

        // ---------------- 链式写后读 ----------------
        // 0x40: ori  x15, x5, 0x00F    -> 0xFFFF_FFFF
        u_cpu.u_imem.mem[idx] = enc_i(12'h00F, 5'd5, 3'b110, 5'd15, 7'b0010011); idx = idx + 1;
        // 0x44: andi x16, x6, 0x0FF    -> 0xFFFF_FFFE & 0xFF = 0x0000_00FE
        u_cpu.u_imem.mem[idx] = enc_i(12'h0FF, 5'd6, 3'b111, 5'd16, 7'b0010011); idx = idx + 1;
        // 0x48: ori  x17, x3, 0x7FF    -> 0x8000_0001 | 0x0000_07FF = 0x8000_07FF
        u_cpu.u_imem.mem[idx] = enc_i(12'h7FF, 5'd3, 3'b110, 5'd17, 7'b0010011); idx = idx + 1;

        // 0x4C: ebreak 停机
        u_cpu.u_imem.mem[idx] = 32'h0010_0073; idx = idx + 1;
        // 0x50: addi x18, x0, 99（停机后不应执行，x18 应为 0）
        u_cpu.u_imem.mem[idx] = enc_i(12'h063, 5'd0, 3'b000, 5'd18, 7'b0010011); idx = idx + 1;

        #21;
        rst_n = 1'b1;

        // ---------------- 控制信号检查（在指令处于 pc 指向那拍偷看 decoder） ----------------
        wait_pc(32'h0000_0010);
        chk_ctrl("ori_ctrl",  4'b0011, 1'b1, 3'b000, 1'b1, 2'b00);

        wait_pc(32'h0000_0014);
        chk_ctrl("andi_ctrl", 4'b0010, 1'b1, 3'b000, 1'b1, 2'b00);

        wait_pc(32'h0000_0030);
        chk_ctrl("ori_x0_regwe", 4'b0011, 1'b1, 3'b000, 1'b1, 2'b00);

        wait_pc(32'h0000_0038);
        chk_ctrl("or_ctrl",   4'b0011, 1'b0, 3'b000, 1'b1, 2'b00);

        wait_pc(32'h0000_003C);
        chk_ctrl("and_ctrl",  4'b0010, 1'b0, 3'b000, 1'b1, 2'b00);

        // 等程序跑到 ebreak 停机
        wait_pc(32'h0000_004C);
        repeat (3) @(posedge clk);
        #1;

        // ---------------- 寄存器结果判读 ----------------
        chk_reg(5'd1,  32'hFFFF_FFFF, "x1_neg1");
        chk_reg(5'd2,  32'h8000_0000, "x2_lui");
        chk_reg(5'd3,  32'h8000_0001, "x3_hi_lo");
        chk_reg(5'd4,  32'h0000_00F0, "x4_mask");

        chk_reg(5'd5,  32'hFFFF_FFFF, "ori_neg_imm_m1");
        chk_reg(5'd6,  32'hFFFF_FFFE, "andi_neg_imm_m2");
        chk_reg(5'd7,  32'hFFFF_F800, "ori_imm_0x800");
        chk_reg(5'd8,  32'h0000_0001, "andi_pos_0x7FF");

        chk_reg(5'd9,  32'h0000_07FF, "ori_x4_0x70F");
        chk_reg(5'd10, 32'h0000_00FF, "andi_0x0FF");
        chk_reg(5'd11, 32'hFFFF_FFFF, "ori_all_ones");
        chk_reg(5'd12, 32'h0000_00F0, "andi_0x0F0");

        chk_reg(5'd0,  32'h0000_0000, "x0_after_ori_x0");
        chk_reg(5'd13, 32'hFFFF_FFFF, "or_rtype");
        chk_reg(5'd14, 32'h8000_0001, "and_rtype");

        chk_reg(5'd15, 32'hFFFF_FFFF, "ori_chain");
        chk_reg(5'd16, 32'h0000_00FE, "andi_chain");
        chk_reg(5'd17, 32'h8000_07FF, "ori_x3_0x7FF");

        chk_reg(5'd18, 32'h0000_0000, "after_ebreak");

        // ---------------- 停机与 pc 检查 ----------------
        checks = checks + 1;
        if (pc !== 32'h0000_004C) begin
            $display("FAIL [ebreak_halt]: pc=0x%08h exp=0x0000004c", pc);
            errors = errors + 1;
        end else begin
            $display("PASS [ebreak_halt]: pc=0x%08h", pc);
        end

        checks = checks + 1;
        if (u_cpu.u_regfile.regs[0] !== 32'h0000_0000) begin
            $display("FAIL [x0_still_zero]: x0=0x%08h", u_cpu.u_regfile.regs[0]);
            errors = errors + 1;
        end else begin
            $display("PASS [x0_still_zero]: x0=0x%08h", u_cpu.u_regfile.regs[0]);
        end

        if (errors == 0)
            $display("=== tb_r2_03_ori_andi PASS: 0 error ===");
        else
            $display("=== tb_r2_03_ori_andi FAIL: %0d error ===", errors);
        $display("checks = %0d", checks);
        $finish;
    end

endmodule
