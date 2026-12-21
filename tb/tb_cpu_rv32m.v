//==========================================================
// 文件名  : tb_cpu_rv32m.v
// 功能    : 整机测试 RV32M 全部 8 条乘除法指令（含除 0 与溢出边界）
//==========================================================
`timescale 1ns / 1ps

module tb_cpu_rv32m;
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

    function [31:0] enc_m;
        input [4:0] rs2, rs1; input [2:0] f3; input [4:0] rd;
        enc_m = {7'b0000001, rs2, rs1, f3, rd, 7'b0110011};
    endfunction

    function [31:0] enc_i;
        input [11:0] imm; input [4:0] rs1; input [2:0] f3; input [4:0] rd;
        enc_i = {imm, rs1, f3, rd, 7'b0010011};
    endfunction

    function [31:0] enc_u;
        input [19:0] imm20; input [4:0] rd;
        enc_u = {imm20, rd, 7'b0110111};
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
        // x1 = -1 (0xFFFF_FFFF), x2 = 2, x3 = 0x8000_0000 (-2^31), x4 = -20, x5 = 3
        u_cpu.u_imem.mem[idx] = enc_i(12'hFFF, 5'd0, 3'b000, 5'd1); idx = idx + 1;
        u_cpu.u_imem.mem[idx] = enc_i(12'h002, 5'd0, 3'b000, 5'd2); idx = idx + 1;
        u_cpu.u_imem.mem[idx] = enc_u(20'h80000, 5'd3);             idx = idx + 1;
        u_cpu.u_imem.mem[idx] = enc_i(12'hFEC, 5'd0, 3'b000, 5'd4); idx = idx + 1;
        u_cpu.u_imem.mem[idx] = enc_i(12'h003, 5'd0, 3'b000, 5'd5); idx = idx + 1;
        // mul x6, x4, x5      -> -20 * 3 = -60 (0xFFFF_FFC4)
        u_cpu.u_imem.mem[idx] = enc_m(5'd5, 5'd4, 3'b000, 5'd6);    idx = idx + 1;
        // mulh x7, x3, x3     -> (-2^31)*(-2^31) high32 = 0x4000_0000
        u_cpu.u_imem.mem[idx] = enc_m(5'd3, 5'd3, 3'b001, 5'd7);    idx = idx + 1;
        // mulhsu x8, x1, x1   -> (-1)*0xFFFFFFFF high32 = 0xFFFF_FFFF
        u_cpu.u_imem.mem[idx] = enc_m(5'd1, 5'd1, 3'b010, 5'd8);    idx = idx + 1;
        // mulhu x9, x1, x1    -> 0xFFFFFFFF*0xFFFFFFFF high32 = 0xFFFF_FFFE
        u_cpu.u_imem.mem[idx] = enc_m(5'd1, 5'd1, 3'b011, 5'd9);    idx = idx + 1;
        // div x10, x4, x5     -> -20 / 3 = -6 (0xFFFF_FFFA)
        u_cpu.u_imem.mem[idx] = enc_m(5'd5, 5'd4, 3'b100, 5'd10);   idx = idx + 1;
        // div x11, x3, x1     -> -2^31 / -1 溢出 = 0x8000_0000
        u_cpu.u_imem.mem[idx] = enc_m(5'd1, 5'd3, 3'b100, 5'd11);   idx = idx + 1;
        // divu x12, x1, x2    -> 0xFFFFFFFF / 2 = 0x7FFF_FFFF
        u_cpu.u_imem.mem[idx] = enc_m(5'd2, 5'd1, 3'b101, 5'd12);   idx = idx + 1;
        // rem x13, x4, x5     -> -20 % 3 = -2 (0xFFFF_FFFE)
        u_cpu.u_imem.mem[idx] = enc_m(5'd5, 5'd4, 3'b110, 5'd13);   idx = idx + 1;
        // remu x14, x1, x2    -> 0xFFFFFFFF % 2 = 1
        u_cpu.u_imem.mem[idx] = enc_m(5'd2, 5'd1, 3'b111, 5'd14);   idx = idx + 1;
        // div x15, x5, x0     -> 除 0 = 0xFFFF_FFFF
        u_cpu.u_imem.mem[idx] = enc_m(5'd0, 5'd5, 3'b100, 5'd15);   idx = idx + 1;
        // remu x16, x5, x0    -> 除 0 余数 = 3
        u_cpu.u_imem.mem[idx] = enc_m(5'd0, 5'd5, 3'b111, 5'd16);   idx = idx + 1;
        // ebreak
        u_cpu.u_imem.mem[idx] = 32'h0010_0073;                      idx = idx + 1;

        rst_n = 1'b0;
        #22;
        rst_n = 1'b1;

        repeat (25) @(posedge clk);
        #1;

        chk_reg(5'd6,  32'hFFFF_FFC4, "mul");
        chk_reg(5'd7,  32'h4000_0000, "mulh");
        chk_reg(5'd8,  32'hFFFF_FFFF, "mulhsu");
        chk_reg(5'd9,  32'hFFFF_FFFE, "mulhu");
        chk_reg(5'd10, 32'hFFFF_FFFA, "div");
        chk_reg(5'd11, 32'h8000_0000, "div_overflow");
        chk_reg(5'd12, 32'h7FFF_FFFF, "divu");
        chk_reg(5'd13, 32'hFFFF_FFFE, "rem");
        chk_reg(5'd14, 32'h0000_0001, "remu");
        chk_reg(5'd15, 32'hFFFF_FFFF, "div_zero");
        chk_reg(5'd16, 32'h0000_0003, "remu_zero");

        if (errors == 0)
            $display("=== tb_cpu_rv32m PASS: 0 error ===");
        else
            $display("=== tb_cpu_rv32m FAIL: %0d error ===", errors);
        $finish;
    end
endmodule
