//==========================================================
// 文件名  : tb_cpu_rv32i_mem.v
// 功能    : 整机测试 RV32I 全部 8 条访存指令（sb/sh/sw + lb/lh/lw/lbu/lhu）
//==========================================================
`timescale 1ns / 1ps

module tb_cpu_rv32i_mem;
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

    function [31:0] enc_s;
        input [11:0] imm; input [4:0] rs2, rs1; input [2:0] f3;
        enc_s = {imm[11:5], rs2, rs1, f3, imm[4:0], 7'b0100011};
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
                $display("FAIL [%0s]: x%0d=0x%08h exp=0x%08h", tag, r, u_cpu.u_regfile.regs[r], exp);
                errors = errors + 1;
            end
        end
    endtask

    initial begin
        errors = 0;
        idx = 0;
        // 构造 x1 = 0x1122_3344
        u_cpu.u_imem.mem[idx] = enc_u(20'h11223, 5'd1, 7'b0110111); idx = idx + 1;
        u_cpu.u_imem.mem[idx] = enc_i(12'h344,   5'd1, 3'b000, 5'd1, 7'b0010011); idx = idx + 1;
        // sw x1, 0(x0) -> mem[0] = 0x1122_3344
        u_cpu.u_imem.mem[idx] = enc_s(12'h000, 5'd1, 5'd0, 3'b010); idx = idx + 1;
        // x2 = 0x0000_00AA; sb x2, 1(x0) -> mem[0] = 0x1122_AA44
        u_cpu.u_imem.mem[idx] = enc_i(12'h0AA, 5'd0, 3'b000, 5'd2, 7'b0010011); idx = idx + 1;
        u_cpu.u_imem.mem[idx] = enc_s(12'h001, 5'd2, 5'd0, 3'b000); idx = idx + 1;
        // x3 = 0x0000_8001 (lui 0x8 + addi 1); sh x3, 2(x0) -> mem[0] = 0x8001_AA44
        u_cpu.u_imem.mem[idx] = enc_u(20'h00008, 5'd3, 7'b0110111); idx = idx + 1;
        u_cpu.u_imem.mem[idx] = enc_i(12'h001,   5'd3, 3'b000, 5'd3, 7'b0010011); idx = idx + 1;
        u_cpu.u_imem.mem[idx] = enc_s(12'h002, 5'd3, 5'd0, 3'b001); idx = idx + 1;
        // lw  x4, 0(x0) -> 0x8001_AA44
        u_cpu.u_imem.mem[idx] = enc_i(12'h000, 5'd0, 3'b010, 5'd4, 7'b0000011); idx = idx + 1;
        // lb  x5, 1(x0) -> 0xFFFF_FFAA (符号扩展)
        u_cpu.u_imem.mem[idx] = enc_i(12'h001, 5'd0, 3'b000, 5'd5, 7'b0000011); idx = idx + 1;
        // lbu x6, 1(x0) -> 0x0000_00AA (零扩展)
        u_cpu.u_imem.mem[idx] = enc_i(12'h001, 5'd0, 3'b100, 5'd6, 7'b0000011); idx = idx + 1;
        // lb  x7, 0(x0) -> 0x0000_0044 (正字节)
        u_cpu.u_imem.mem[idx] = enc_i(12'h000, 5'd0, 3'b000, 5'd7, 7'b0000011); idx = idx + 1;
        // lh  x8, 2(x0) -> 0xFFFF_8001 (负半字符号扩展)
        u_cpu.u_imem.mem[idx] = enc_i(12'h002, 5'd0, 3'b001, 5'd8, 7'b0000011); idx = idx + 1;
        // lhu x9, 2(x0) -> 0x0000_8001 (无符号半字零扩展)
        u_cpu.u_imem.mem[idx] = enc_i(12'h002, 5'd0, 3'b101, 5'd9, 7'b0000011); idx = idx + 1;
        // ebreak
        u_cpu.u_imem.mem[idx] = 32'h0010_0073; idx = idx + 1;

        rst_n = 1'b0;
        #22;
        rst_n = 1'b1;

        repeat (25) @(posedge clk);
        #1;

        chk_reg(5'd4, 32'h8001_AA44, "lw_after_sb_sh");
        chk_reg(5'd5, 32'hFFFF_FFAA, "lb_neg");
        chk_reg(5'd6, 32'h0000_00AA, "lbu_neg");
        chk_reg(5'd7, 32'h0000_0044, "lb_pos");
        chk_reg(5'd8, 32'hFFFF_8001, "lh_neg");
        chk_reg(5'd9, 32'h0000_8001, "lhu_neg");

        if (errors == 0)
            $display("=== tb_cpu_rv32i_mem PASS: 0 error ===");
        else
            $display("=== tb_cpu_rv32i_mem FAIL: %0d error ===", errors);
        $finish;
    end
endmodule
