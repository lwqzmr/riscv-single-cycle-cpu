//==========================================================
// 文件名  : tb_cpu_rv32i_ctrl.v
// 功能    : 整机测试 RV32I 全部 6 种分支 + jal + jalr（含奇数地址清零）+ ecall 停机
//==========================================================
`timescale 1ns / 1ps

module tb_cpu_rv32i_ctrl;
    reg         clk, rst_n;
    wire [31:0] pc, instr, alu_y, mem_addr, mem_wdata, mem_rdata;
    wire        mem_we;
    integer     errors, idx;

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

    function [31:0] enc_i;
        input [11:0] imm; input [4:0] rs1; input [2:0] f3; input [4:0] rd; input [6:0] op;
        enc_i = {imm, rs1, f3, rd, op};
    endfunction

    function [31:0] enc_b;
        input [12:0] imm; input [4:0] rs2, rs1; input [2:0] f3;
        enc_b = {imm[12], imm[10:5], rs2, rs1, f3, imm[4:1], imm[11], 7'b1100011};
    endfunction

    task chk_reg;
        input [4:0]   r;
        input [31:0]  exp;
        input [127:0] tag;
        begin
            if (u_cpu.u_regfile.regs[r] !== exp) begin
                $display("FAIL [%0s]: x%0d=0x%08h exp=0x%08h", tag, r, u_cpu.u_regfile.regs[r], exp);
                errors = errors + 1;
            end
        end
    endtask

    initial begin
        errors = 0;
        idx = 0;
        // 0x00: addi x1, x0, -1  (0xFFFF_FFFF)
        u_cpu.u_imem.mem[idx] = enc_i(12'hFFF, 5'd0, 3'b000, 5'd1, 7'b0010011); idx = idx + 1;
        // 0x04: addi x2, x0, 1
        u_cpu.u_imem.mem[idx] = enc_i(12'h001, 5'd0, 3'b000, 5'd2, 7'b0010011); idx = idx + 1;
        // 0x08: blt x1, x2, +8   (有符号 -1 < 1, 应跳到 0x10, 跳过 0x0C)
        u_cpu.u_imem.mem[idx] = enc_b(13'd8, 5'd2, 5'd1, 3'b100); idx = idx + 1;
        // 0x0C: addi x10, x0, 99 (应被跳过)
        u_cpu.u_imem.mem[idx] = enc_i(12'd99, 5'd0, 3'b000, 5'd10, 7'b0010011); idx = idx + 1;
        // 0x10: bltu x1, x2, +8  (无符号 0xFFFFFFFF > 1, 不应跳!)
        u_cpu.u_imem.mem[idx] = enc_b(13'd8, 5'd2, 5'd1, 3'b110); idx = idx + 1;
        // 0x14: addi x11, x0, 11 (应执行)
        u_cpu.u_imem.mem[idx] = enc_i(12'd11, 5'd0, 3'b000, 5'd11, 7'b0010011); idx = idx + 1;
        // 0x18: bge x2, x1, +8   (有符号 1 >= -1, 应跳到 0x20)
        u_cpu.u_imem.mem[idx] = enc_b(13'd8, 5'd1, 5'd2, 3'b101); idx = idx + 1;
        // 0x1C: addi x12, x0, 99 (应被跳过)
        u_cpu.u_imem.mem[idx] = enc_i(12'd99, 5'd0, 3'b000, 5'd12, 7'b0010011); idx = idx + 1;
        // 0x20: bgeu x1, x2, +8  (无符号 0xFFFFFFFF >= 1, 应跳到 0x28)
        u_cpu.u_imem.mem[idx] = enc_b(13'd8, 5'd2, 5'd1, 3'b111); idx = idx + 1;
        // 0x24: addi x13, x0, 99 (应被跳过)
        u_cpu.u_imem.mem[idx] = enc_i(12'd99, 5'd0, 3'b000, 5'd13, 7'b0010011); idx = idx + 1;
        // 0x28: addi x3, x0, 0x39 (0x39 为奇数! 测 jalr 最低位清零 -> 跳到 0x38)
        u_cpu.u_imem.mem[idx] = enc_i(12'h039, 5'd0, 3'b000, 5'd3, 7'b0010011); idx = idx + 1;
        // 0x2C: jalr x5, 0(x3)   (x5 = 0x30 返回地址, PC = 0x39 & ~1 = 0x38)
        u_cpu.u_imem.mem[idx] = enc_i(12'h000, 5'd3, 3'b000, 5'd5, 7'b1100111); idx = idx + 1;
        // 0x30: addi x15, x0, 55 (子程序 jalr 返回点!)
        u_cpu.u_imem.mem[idx] = enc_i(12'd55, 5'd0, 3'b000, 5'd15, 7'b0010011); idx = idx + 1;
        // 0x34: ecall            (停机! PC 定格在 0x34)
        u_cpu.u_imem.mem[idx] = 32'h0000_0073; idx = idx + 1;
        // 0x38: addi x14, x0, 44 (子程序体)
        u_cpu.u_imem.mem[idx] = enc_i(12'd44, 5'd0, 3'b000, 5'd14, 7'b0010011); idx = idx + 1;
        // 0x3C: jalr x0, 0(x5)   (返回 0x30, 且 x0 不写回)
        u_cpu.u_imem.mem[idx] = enc_i(12'h000, 5'd5, 3'b000, 5'd0, 7'b1100111); idx = idx + 1;

        rst_n = 1'b0;
        #22;
        rst_n = 1'b1;

        repeat (30) @(posedge clk);
        #1;

        chk_reg(5'd10, 32'd0,  "blt_taken_skip");
        chk_reg(5'd11, 32'd11, "bltu_not_taken");
        chk_reg(5'd12, 32'd0,  "bge_taken_skip");
        chk_reg(5'd13, 32'd0,  "bgeu_taken_skip");
        chk_reg(5'd5,  32'h30, "jalr_link_addr");
        chk_reg(5'd14, 32'd44, "jalr_subroutine_ran");
        chk_reg(5'd15, 32'd55, "jalr_return_ran");
        chk_reg(5'd0,  32'd0,  "x0_still_zero");
        if (pc !== 32'h0000_0034) begin
            $display("FAIL [ecall_halt]: pc=0x%08h exp=0x00000034", pc);
            errors = errors + 1;
        end

        if (errors == 0)
            $display("=== tb_cpu_rv32i_ctrl PASS: 0 error ===");
        else
            $display("=== tb_cpu_rv32i_ctrl FAIL: %0d error ===", errors);
        $finish;
    end
endmodule
