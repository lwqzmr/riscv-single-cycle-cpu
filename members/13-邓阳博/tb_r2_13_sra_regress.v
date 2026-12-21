//==========================================================
// 文件名  : tb_r2_13_sra_regress.v
// 模块名  : tb_r2_13_sra_regress
// 功能    : 13 号认领指令 sra / srai 整机自检（直接例化 cpu_top）
// 日期    : 2026-12-21
// 覆盖    :
//   ① 负数 0x8000_0000 算术右移高位补 1（sra / srai 各一条）
//   ② 正数 0x4000_0000 算术右移高位补 0（sra / srai 各一条）
//   ③ 移位量取低 5 位（shamt=4，源寄存器给 36，低 5 位仍为 4）
//   ④ 混合背景：addi 先置数，避免依赖寄存器复位值
// 说明    : 指令经 imem 直接写入；被写回寄存器选用 x21~x25，避免与
//           背景 addi 使用的 x1/x2/x3/x7 编号冲突。
//==========================================================
`timescale 1ns / 1ps

module tb_r2_13_sra_regress;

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

    // R 型编码：{funct7, rs2, rs1, funct3, rd, opcode}
    function [31:0] enc_r;
        input [6:0]  f7;
        input [4:0]  rs2, rs1, rd;
        input [2:0]  f3;
        begin
            enc_r = {f7, rs2, rs1, f3, rd, 7'b0110011};
        end
    endfunction

    // I 型编码：{imm[11:0], rs1, funct3, rd, opcode}
    function [31:0] enc_i;
        input [11:0] imm;
        input [4:0]  rs1, rd;
        input [2:0]  f3;
        input [6:0]  op;
        enc_i = {imm, rs1, f3, rd, op};
    endfunction

    task chk_reg;
        input [4:0]   r;
        input [31:0]  exp;
        input [127:0] tag;
        begin
            if (u_cpu.u_regfile.regs[r] !== exp) begin
                $display("FAIL [%0s]: x%0d=0x%08h exp=0x%08h", tag, r,
                         u_cpu.u_regfile.regs[r], exp);
                errors = errors + 1;
            end else begin
                $display("PASS [%0s]: x%0d=0x%08h", tag, r,
                         u_cpu.u_regfile.regs[r]);
            end
        end
    endtask

    initial begin
        errors = 0;
        idx = 0;

        // 0x00: addi x1, x0, 1    -> x1 = 1（背景置数）
        u_cpu.u_imem.mem[idx] = enc_i(12'h001, 5'd0, 5'd1, 3'b000, 7'b0010011); idx = idx + 1;
        // 0x04: addi x2, x0, 4    -> x2 = 4（移位量）
        u_cpu.u_imem.mem[idx] = enc_i(12'h004, 5'd0, 5'd2, 3'b000, 7'b0010011); idx = idx + 1;
        // 0x08: addi x3, x0, 36   -> x3 = 36（低 5 位 = 4，测移位量截断）
        u_cpu.u_imem.mem[idx] = enc_i(12'h024, 5'd0, 5'd3, 3'b000, 7'b0010011); idx = idx + 1;

        // ---- 边界①：负数 0x8000_0000，算术右移补 1 ----
        // 0x0C: lui x4, 0x80000   -> x4 = 0x8000_0000
        u_cpu.u_imem.mem[idx] = {20'h80000, 5'd4, 7'b0110111}; idx = idx + 1;
        // 0x10: srai x21, x4, 4   -> 0x8000_0000 >> 4 = 0xF800_0000（补 1）
        u_cpu.u_imem.mem[idx] = enc_i(12'h404, 5'd4, 5'd21, 3'b101, 7'b0010011); idx = idx + 1;
        // 0x14: sra x22, x4, x1   -> 0x8000_0000 >> 1 = 0xC000_0000（补 1）
        //       机器码 40125B33：f7=0100000 rs2=x1 rs1=x4 f3=101 rd=x22
        u_cpu.u_imem.mem[idx] = 32'h40125B33; idx = idx + 1;

        // ---- 边界②：正数 0x4000_0000，算术右移补 0 ----
        // 0x18: lui x10, 0x40000  -> x10 = 0x4000_0000
        u_cpu.u_imem.mem[idx] = {20'h40000, 5'd10, 7'b0110111}; idx = idx + 1;
        // 0x1C: srai x23, x10, 4  -> 0x4000_0000 >> 4 = 0x0400_0000（补 0）
        u_cpu.u_imem.mem[idx] = enc_i(12'h004, 5'd10, 5'd23, 3'b101, 7'b0010011); idx = idx + 1;
        // 0x20: sra x24, x10, x2  -> 0x4000_0000 >> 4 = 0x0400_0000（补 0）
        //       机器码 40255C33：f7=0100000 rs2=x2 rs1=x10 f3=101 rd=x24
        u_cpu.u_imem.mem[idx] = 32'h40255C33; idx = idx + 1;

        // ---- 边界③：移位量截断（shamt=4，源寄存器给 36，低 5 位仍为 4）----
        // 0x24: sra x25, x10, x3  -> 0x4000_0000 >> (36[4:0]=4) = 0x0400_0000
        //       机器码 40355CB3：f7=0100000 rs2=x3 rs1=x10 f3=101 rd=x25
        u_cpu.u_imem.mem[idx] = 32'h40355CB3; idx = idx + 1;

        // 0x28: ebreak 停机
        u_cpu.u_imem.mem[idx] = 32'h0010_0073; idx = idx + 1;

        rst_n = 1'b0;
        #22;
        rst_n = 1'b1;

        repeat (24) @(posedge clk);
        #1;

        // 背景
        chk_reg(5'd1,  32'h0000_0001, "addi_x1");
        chk_reg(5'd2,  32'h0000_0004, "addi_x2");
        chk_reg(5'd3,  32'h0000_0024, "addi_x3");

        // 负数补 1
        chk_reg(5'd21, 32'hF800_0000, "srai_neg4");
        chk_reg(5'd22, 32'hC000_0000, "sra_neg1");

        // 正数补 0
        chk_reg(5'd23, 32'h0400_0000, "srai_pos4");
        chk_reg(5'd24, 32'h0400_0000, "sra_pos4");

        // 移位量截断
        chk_reg(5'd25, 32'h0400_0000, "sra_shamt_trunc");

        if (pc !== 32'h0000_0028) begin
            $display("FAIL [ebreak_halt]: pc=0x%08h exp=0x00000028", pc);
            errors = errors + 1;
        end

        if (errors == 0)
            $display("=== tb_r2_13_sra_regress PASS: 0 error ===");
        else
            $display("=== tb_r2_13_sra_regress FAIL: %0d error ===", errors);
        $finish;
    end

endmodule
