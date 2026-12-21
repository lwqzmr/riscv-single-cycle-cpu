//==========================================================
// 文件名  : tb_r2_10_slt_family.v
// 功能    : 第二轮整机自检：slt / slti / sltu / sltiu
// 覆盖    : -1 与 +1、有符号 vs 无符号、相等为 0、判零惯用法、
//           I 型立即数符号扩展、极值、x0 写保护、ebreak 停机
// 说明    : 直接例化 cpu_top，只读检查内部寄存器，不修改 RTL
//==========================================================
`timescale 1ns / 1ps

module tb_r2_10_slt_family;
    reg         clk, rst_n;
    wire [31:0] pc, instr, alu_y, mem_addr, mem_wdata, mem_rdata;
    wire        mem_we;
    integer     errors, idx;
    reg         halt_reported;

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

    // 每条指令执行时打印关键控制信号，便于全通路判读
    always @(posedge clk) begin
        if (rst_n && (!u_cpu.halt || !halt_reported)) begin
            $display("t=%0t pc=0x%08h instr=0x%08h alu_y=0x%08h reg_we=%b mem_we=%b wb_sel=%b imm_sel=%b alu_op=%b alu_b_sel=%b halt=%b",
                     $time, pc, instr, alu_y, u_cpu.reg_we, mem_we,
                     u_cpu.wb_sel, u_cpu.imm_sel, u_cpu.alu_op,
                     u_cpu.alu_b_sel, u_cpu.halt);
            if (u_cpu.halt)
                halt_reported = 1'b1;
        end
    end

    initial begin
        errors = 0;
        idx = 0;
        halt_reported = 1'b0;

        // 0x00: addi x1, x0, -1          -> x1 = 0xFFFF_FFFF
        u_cpu.u_imem.mem[idx] = enc_i(12'hFFF, 5'd0, 3'b000, 5'd1, 7'b0010011); idx = idx + 1;
        // 0x04: addi x2, x0, +1          -> x2 = 0x0000_0001
        u_cpu.u_imem.mem[idx] = enc_i(12'h001, 5'd0, 3'b000, 5'd2, 7'b0010011); idx = idx + 1;
        // 0x08: slt x3, x1, x2           -> (-1 < 1) = 1
        u_cpu.u_imem.mem[idx] = enc_r(7'b0000000, 5'd2, 5'd1, 3'b010, 5'd3); idx = idx + 1;
        // 0x0C: slti x4, x1, 1           -> (-1 < 1) = 1
        u_cpu.u_imem.mem[idx] = enc_i(12'h001, 5'd1, 3'b010, 5'd4, 7'b0010011); idx = idx + 1;
        // 0x10: sltu x5, x1, x2          -> (0xFFFF_FFFF < 1) = 0
        u_cpu.u_imem.mem[idx] = enc_r(7'b0000000, 5'd2, 5'd1, 3'b011, 5'd5); idx = idx + 1;
        // 0x14: sltiu x6, x1, 1          -> (0xFFFF_FFFF < 1) = 0
        u_cpu.u_imem.mem[idx] = enc_i(12'h001, 5'd1, 3'b011, 5'd6, 7'b0010011); idx = idx + 1;

        // 0x18: addi x7, x0, 5
        u_cpu.u_imem.mem[idx] = enc_i(12'h005, 5'd0, 3'b000, 5'd7, 7'b0010011); idx = idx + 1;
        // 0x1C: addi x8, x0, 5
        u_cpu.u_imem.mem[idx] = enc_i(12'h005, 5'd0, 3'b000, 5'd8, 7'b0010011); idx = idx + 1;
        // 0x20: slt x9, x7, x8           -> (5 < 5) = 0
        u_cpu.u_imem.mem[idx] = enc_r(7'b0000000, 5'd8, 5'd7, 3'b010, 5'd9); idx = idx + 1;
        // 0x24: sltu x10, x7, x8         -> (5 < 5) = 0
        u_cpu.u_imem.mem[idx] = enc_r(7'b0000000, 5'd8, 5'd7, 3'b011, 5'd10); idx = idx + 1;
        // 0x28: slti x11, x7, 5          -> (5 < 5) = 0
        u_cpu.u_imem.mem[idx] = enc_i(12'h005, 5'd7, 3'b010, 5'd11, 7'b0010011); idx = idx + 1;
        // 0x2C: sltiu x12, x7, 5         -> (5 < 5) = 0
        u_cpu.u_imem.mem[idx] = enc_i(12'h005, 5'd7, 3'b011, 5'd12, 7'b0010011); idx = idx + 1;

        // 0x30: sltiu x13, x0, 1         -> 判零惯用法：0 < 1 = 1
        u_cpu.u_imem.mem[idx] = enc_i(12'h001, 5'd0, 3'b011, 5'd13, 7'b0010011); idx = idx + 1;
        // 0x34: sltiu x14, x2, 1         -> 1 < 1 = 0
        u_cpu.u_imem.mem[idx] = enc_i(12'h001, 5'd2, 3'b011, 5'd14, 7'b0010011); idx = idx + 1;
        // 0x38: slti x15, x0, 1          -> 0 < 1 = 1
        u_cpu.u_imem.mem[idx] = enc_i(12'h001, 5'd0, 3'b010, 5'd15, 7'b0010011); idx = idx + 1;

        // 0x3C: lui x16, 0x80000         -> x16 = 0x8000_0000 (-2^31)
        u_cpu.u_imem.mem[idx] = enc_u(20'h80000, 5'd16, 7'b0110111); idx = idx + 1;
        // 0x40: addi x17, x16, -1        -> x17 = 0x7FFF_FFFF (+2^31-1)
        u_cpu.u_imem.mem[idx] = enc_i(12'hFFF, 5'd16, 3'b000, 5'd17, 7'b0010011); idx = idx + 1;
        // 0x44: slt x18, x16, x17        -> 有符号极值：1
        u_cpu.u_imem.mem[idx] = enc_r(7'b0000000, 5'd17, 5'd16, 3'b010, 5'd18); idx = idx + 1;
        // 0x48: sltu x19, x16, x17       -> 无符号极值：0
        u_cpu.u_imem.mem[idx] = enc_r(7'b0000000, 5'd17, 5'd16, 3'b011, 5'd19); idx = idx + 1;

        // 0x4C: slti x20, x2, -1         -> 立即数 -1 符号扩展：1 < -1 = 0
        u_cpu.u_imem.mem[idx] = enc_i(12'hFFF, 5'd2, 3'b010, 5'd20, 7'b0010011); idx = idx + 1;
        // 0x50: sltiu x21, x2, -1        -> 立即数 -1 视为 0xFFFF_FFFF：1 < 0xFFFFFFFF = 1
        u_cpu.u_imem.mem[idx] = enc_i(12'hFFF, 5'd2, 3'b011, 5'd21, 7'b0010011); idx = idx + 1;

        // 0x54: sltiu x0, x0, 1          -> 结果 1，但 rd=x0 必须丢弃
        u_cpu.u_imem.mem[idx] = enc_i(12'h001, 5'd0, 3'b011, 5'd0, 7'b0010011); idx = idx + 1;
        // 0x58: ebreak                   -> 停机，PC 保持 0x58
        u_cpu.u_imem.mem[idx] = 32'h0010_0073; idx = idx + 1;
        // 0x5C: addi x22, x0, 99         -> 不应被执行
        u_cpu.u_imem.mem[idx] = enc_i(12'h063, 5'd0, 3'b000, 5'd22, 7'b0010011); idx = idx + 1;

        rst_n = 1'b0;
        #22;
        rst_n = 1'b1;

        repeat (40) @(posedge clk);
        #1;

        chk_reg(5'd1,  32'hFFFF_FFFF, "src_neg1");
        chk_reg(5'd2,  32'h0000_0001, "src_plus1");
        chk_reg(5'd3,  32'h0000_0001, "slt_neg1_plus1");
        chk_reg(5'd4,  32'h0000_0001, "slti_neg1_1");
        chk_reg(5'd5,  32'h0000_0000, "sltu_neg1_plus1");
        chk_reg(5'd6,  32'h0000_0000, "sltiu_neg1_1");
        chk_reg(5'd9,  32'h0000_0000, "slt_equal");
        chk_reg(5'd10, 32'h0000_0000, "sltu_equal");
        chk_reg(5'd11, 32'h0000_0000, "slti_equal");
        chk_reg(5'd12, 32'h0000_0000, "sltiu_equal");
        chk_reg(5'd13, 32'h0000_0001, "sltiu_zero_idiom");
        chk_reg(5'd14, 32'h0000_0000, "sltiu_1_1");
        chk_reg(5'd15, 32'h0000_0001, "slti_0_1");
        chk_reg(5'd16, 32'h8000_0000, "src_min_int");
        chk_reg(5'd17, 32'h7FFF_FFFF, "src_max_int");
        chk_reg(5'd18, 32'h0000_0001, "slt_min_max");
        chk_reg(5'd19, 32'h0000_0000, "sltu_min_max");
        chk_reg(5'd20, 32'h0000_0000, "slti_imm_neg1");
        chk_reg(5'd21, 32'h0000_0001, "sltiu_imm_neg1");
        chk_reg(5'd0,  32'h0000_0000, "x0_write_ignored");
        chk_reg(5'd22, 32'h0000_0000, "ebreak_skip");

        if (pc !== 32'h0000_0058) begin
            $display("FAIL [ebreak_halt]: pc=0x%08h exp=0x00000058", pc);
            errors = errors + 1;
        end

        if (errors == 0)
            $display("=== tb_r2_10_slt_family PASS: 0 error ===");
        else
            $display("=== tb_r2_10_slt_family FAIL: %0d error ===", errors);

        $finish;
    end
endmodule
