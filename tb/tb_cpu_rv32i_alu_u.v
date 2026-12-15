//==========================================================
// 文件名  : tb_cpu_rv32i_alu_u.v
// 功能    : 整机测试 RV32I 全部 19 条 R/I 运算指令 + lui/auipc + fence + ebreak 停机
//==========================================================
`timescale 1ns / 1ps

module tb_cpu_rv32i_alu_u;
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
                $display("FAIL [%0s]: x%0d=0x%08h exp=0x%08h", tag, r, u_cpu.u_regfile.regs[r], exp);
                errors = errors + 1;
            end
        end
    endtask

    initial begin
        errors = 0;
        idx = 0;
        // 0x00: lui x1, 0x80000          -> x1 = 0x8000_0000 (-2^31)
        u_cpu.u_imem.mem[idx] = enc_u(20'h80000, 5'd1, 7'b0110111); idx = idx + 1;
        // 0x04: auipc x2, 0x00001        -> x2 = 0x0000_0004 + 0x0000_1000 = 0x0000_1004
        u_cpu.u_imem.mem[idx] = enc_u(20'h00001, 5'd2, 7'b0010111); idx = idx + 1;
        // 0x08: addi x3, x0, -1          -> x3 = 0xFFFF_FFFF (-1)
        u_cpu.u_imem.mem[idx] = enc_i(12'hFFF, 5'd0, 3'b000, 5'd3, 7'b0010011); idx = idx + 1;
        // 0x0C: addi x4, x0, 1           -> x4 = 1
        u_cpu.u_imem.mem[idx] = enc_i(12'h001, 5'd0, 3'b000, 5'd4, 7'b0010011); idx = idx + 1;
        // 0x10: slti x5, x3, 1           -> (-1 < 1) = 1
        u_cpu.u_imem.mem[idx] = enc_i(12'h001, 5'd3, 3'b010, 5'd5, 7'b0010011); idx = idx + 1;
        // 0x14: sltiu x6, x3, 1          -> (0xFFFFFFFF < 1) = 0
        u_cpu.u_imem.mem[idx] = enc_i(12'h001, 5'd3, 3'b011, 5'd6, 7'b0010011); idx = idx + 1;
        // 0x18: xori x7, x3, 0x0F0       -> 0xFFFF_FF0F
        u_cpu.u_imem.mem[idx] = enc_i(12'h0F0, 5'd3, 3'b100, 5'd7, 7'b0010011); idx = idx + 1;
        // 0x1C: ori x8, x4, 0x0A0        -> 0x0000_00A1
        u_cpu.u_imem.mem[idx] = enc_i(12'h0A0, 5'd4, 3'b110, 5'd8, 7'b0010011); idx = idx + 1;
        // 0x20: andi x9, x8, 0x00F       -> 0x0000_0001
        u_cpu.u_imem.mem[idx] = enc_i(12'h00F, 5'd8, 3'b111, 5'd9, 7'b0010011); idx = idx + 1;
        // 0x24: slli x10, x4, 4          -> 0x0000_0010
        u_cpu.u_imem.mem[idx] = enc_i(12'h004, 5'd4, 3'b001, 5'd10, 7'b0010011); idx = idx + 1;
        // 0x28: srli x11, x1, 4          -> 0x0800_0000 (逻辑右移补 0)
        u_cpu.u_imem.mem[idx] = enc_i(12'h004, 5'd1, 3'b101, 5'd11, 7'b0010011); idx = idx + 1;
        // 0x2C: srai x12, x1, 4          -> 0xF800_0000 (算术右移补 1)
        u_cpu.u_imem.mem[idx] = enc_i(12'h404, 5'd1, 3'b101, 5'd12, 7'b0010011); idx = idx + 1;
        // 0x30: addi x13, x0, 36         -> x13 = 36 (低5位=4, 测移位量截断)
        u_cpu.u_imem.mem[idx] = enc_i(12'h024, 5'd0, 3'b000, 5'd13, 7'b0010011); idx = idx + 1;
        // 0x34: sll x14, x4, x13         -> 1 << 4 = 16
        u_cpu.u_imem.mem[idx] = enc_r(7'b0000000, 5'd13, 5'd4, 3'b001, 5'd14); idx = idx + 1;
        // 0x38: srl x15, x1, x13         -> 0x0800_0000
        u_cpu.u_imem.mem[idx] = enc_r(7'b0000000, 5'd13, 5'd1, 3'b101, 5'd15); idx = idx + 1;
        // 0x3C: sra x16, x1, x13         -> 0xF800_0000
        u_cpu.u_imem.mem[idx] = enc_r(7'b0100000, 5'd13, 5'd1, 3'b101, 5'd16); idx = idx + 1;
        // 0x40: slt x17, x3, x4          -> (-1 < 1) = 1
        u_cpu.u_imem.mem[idx] = enc_r(7'b0000000, 5'd4, 5'd3, 3'b010, 5'd17); idx = idx + 1;
        // 0x44: sltu x18, x3, x4         -> (0xFFFFFFFF < 1) = 0
        u_cpu.u_imem.mem[idx] = enc_r(7'b0000000, 5'd4, 5'd3, 3'b011, 5'd18); idx = idx + 1;
        // 0x48: xor x19, x8, x7          -> 0x0000_00A1 ^ 0xFFFF_FF0F = 0xFFFF_FFAE
        u_cpu.u_imem.mem[idx] = enc_r(7'b0000000, 5'd7, 5'd8, 3'b100, 5'd19); idx = idx + 1;
        // 0x4C: add x20, x10, x14        -> 16 + 16 = 32
        u_cpu.u_imem.mem[idx] = enc_r(7'b0000000, 5'd14, 5'd10, 3'b000, 5'd20); idx = idx + 1;
        // 0x50: sub x21, x14, x4         -> 16 - 1 = 15
        u_cpu.u_imem.mem[idx] = enc_r(7'b0100000, 5'd4, 5'd14, 3'b000, 5'd21); idx = idx + 1;
        // 0x54: or  x22, x20, x21        -> 32 | 15 = 47 (0x2F)
        u_cpu.u_imem.mem[idx] = enc_r(7'b0000000, 5'd21, 5'd20, 3'b110, 5'd22); idx = idx + 1;
        // 0x58: and x23, x22, x21        -> 47 & 15 = 15 (0x0F)
        u_cpu.u_imem.mem[idx] = enc_r(7'b0000000, 5'd21, 5'd22, 3'b111, 5'd23); idx = idx + 1;
        // 0x5C: fence (nop)
        u_cpu.u_imem.mem[idx] = 32'h0FF0_000F; idx = idx + 1;
        // 0x60: ebreak (halt! PC 应定格在 0x60，不执行后面指令)
        u_cpu.u_imem.mem[idx] = 32'h0010_0073; idx = idx + 1;
        // 0x64: addi x24, x0, 99 (不应被执行)
        u_cpu.u_imem.mem[idx] = enc_i(12'h063, 5'd0, 3'b000, 5'd24, 7'b0010011); idx = idx + 1;

        rst_n = 1'b0;
        #22;
        rst_n = 1'b1;

        repeat (35) @(posedge clk);
        #1;

        chk_reg(5'd1,  32'h8000_0000, "lui");
        chk_reg(5'd2,  32'h0000_1004, "auipc");
        chk_reg(5'd5,  32'h0000_0001, "slti");
        chk_reg(5'd6,  32'h0000_0000, "sltiu");
        chk_reg(5'd7,  32'hFFFF_FF0F, "xori");
        chk_reg(5'd8,  32'h0000_00A1, "ori");
        chk_reg(5'd9,  32'h0000_0001, "andi");
        chk_reg(5'd10, 32'h0000_0010, "slli");
        chk_reg(5'd11, 32'h0800_0000, "srli");
        chk_reg(5'd12, 32'hF800_0000, "srai");
        chk_reg(5'd14, 32'h0000_0010, "sll");
        chk_reg(5'd15, 32'h0800_0000, "srl");
        chk_reg(5'd16, 32'hF800_0000, "sra");
        chk_reg(5'd17, 32'h0000_0001, "slt");
        chk_reg(5'd18, 32'h0000_0000, "sltu");
        chk_reg(5'd19, 32'hFFFF_FFAE, "xor");
        chk_reg(5'd20, 32'h0000_0020, "add");
        chk_reg(5'd21, 32'h0000_000F, "sub");
        chk_reg(5'd22, 32'h0000_002F, "or");
        chk_reg(5'd23, 32'h0000_000F, "and");
        chk_reg(5'd24, 32'h0000_0000, "ebreak_skip");
        if (pc !== 32'h0000_0060) begin
            $display("FAIL [ebreak_halt]: pc=0x%08h exp=0x00000060", pc);
            errors = errors + 1;
        end

        if (errors == 0)
            $display("=== tb_cpu_rv32i_alu_u PASS: 0 error ===");
        else
            $display("=== tb_cpu_rv32i_alu_u FAIL: %0d error ===", errors);
        $finish;
    end
endmodule
