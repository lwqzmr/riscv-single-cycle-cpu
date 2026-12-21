//==========================================================
// 文件名  : tb_r2_05_sll_slli.v
// 模块名  : tb_r2_05_sll_slli
// 功能    : 第二轮 05 号任务——sll / slli 逻辑左移端到端自检整机测试台
//           直接例化 cpu_top（v2.1 底座），17 个用例 / 19 项检查
// 作者    : 05 周祖阳
// 日期    : 2026-12-21
// 运行    : iverilog -g2001 -o out.vvp rtl/*.v members/05-周祖阳/tb_r2_05_sll_slli.v
//           vvp out.vvp
//==========================================================
`timescale 1ns / 1ps

module tb_r2_05_sll_slli;

    reg         clk;
    reg         rst_n;
    wire [31:0] pc, instr, alu_y, mem_addr, mem_wdata, mem_rdata;
    wire        mem_we;

    integer     errors;
    integer     checks;
    integer     idx;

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

    // R 型指令编码
    function [31:0] enc_r;
        input [6:0] f7;
        input [4:0] rs2, rs1;
        input [2:0] f3;
        input [4:0] rd;
        begin
            enc_r = {f7, rs2, rs1, f3, rd, 7'b0110011};
        end
    endfunction

    // I 型指令编码（含 slli：imm[11:5]=funct7=0000000, imm[4:0]=shamt）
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

    // U 型指令编码
    function [31:0] enc_u;
        input [19:0] imm20;
        input [4:0]  rd;
        input [6:0]  op;
        begin
            enc_u = {imm20, rd, op};
        end
    endfunction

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

    initial begin
        errors = 0;
        checks = 0;
        idx    = 0;

        // ---------------- 准备源操作数（x1/x2/x3/x10）与移位量（x5/x6/x7/x9） ----------------
        // 0x00: addi x1, x0, 1          -> x1 = 0x0000_0001
        u_cpu.u_imem.mem[idx] = enc_i(12'h001, 5'd0, 3'b000, 5'd1, 7'b0010011); idx = idx + 1;
        // 0x04: lui  x2, 0x80000        -> x2 = 0x8000_0000（最高位为 1）
        u_cpu.u_imem.mem[idx] = enc_u(20'h80000, 5'd2, 7'b0110111); idx = idx + 1;
        // 0x08: addi x3, x2, 1          -> x3 = 0x8000_0001（最高位、最低位都为 1）
        u_cpu.u_imem.mem[idx] = enc_i(12'h001, 5'd2, 3'b000, 5'd3, 7'b0010011); idx = idx + 1;
        // 0x0C: addi x5, x0, 36         -> x5 = 36 (0x24)    移位量 >= 32，低 5 位 = 4
        u_cpu.u_imem.mem[idx] = enc_i(12'h024, 5'd0, 3'b000, 5'd5, 7'b0010011); idx = idx + 1;
        // 0x10: addi x6, x0, 32         -> x6 = 32 (0x20)    低 5 位 = 0（边界）
        u_cpu.u_imem.mem[idx] = enc_i(12'h020, 5'd0, 3'b000, 5'd6, 7'b0010011); idx = idx + 1;
        // 0x14: addi x7, x0, -31        -> x7 = 0xFFFF_FFE1  高位全 1，低 5 位 = 1
        u_cpu.u_imem.mem[idx] = enc_i(12'hFE1, 5'd0, 3'b000, 5'd7, 7'b0010011); idx = idx + 1;
        // 0x18: addi x9, x0, 31         -> x9 = 31 (0x1F)    最大合法移位量
        u_cpu.u_imem.mem[idx] = enc_i(12'h01F, 5'd0, 3'b000, 5'd9, 7'b0010011); idx = idx + 1;
        // 0x1C: lui  x10, 0xA5A56       -> x10 = 0xA5A5_6000
        u_cpu.u_imem.mem[idx] = enc_u(20'hA5A56, 5'd10, 7'b0110111); idx = idx + 1;
        // 0x20: addi x10, x10, 0xA5A    -> 0xA5A5_6000 + 0xFFFF_FA5A = 0xA5A5_5A5A
        u_cpu.u_imem.mem[idx] = enc_i(12'hA5A, 5'd10, 3'b000, 5'd10, 7'b0010011); idx = idx + 1;

        // ---------------- slli（I 型，funct7=0000000，funct3=001） ----------------
        // 0x24: slli x11, x1, 0         -> 0x0000_0001  边界：移位量 0 保持不变
        u_cpu.u_imem.mem[idx] = enc_i(12'h000, 5'd1, 3'b001, 5'd11, 7'b0010011); idx = idx + 1;
        // 0x28: slli x12, x3, 1         -> 0x0000_0002  边界：最高位移出丢弃、低位补 0
        u_cpu.u_imem.mem[idx] = enc_i(12'h001, 5'd3, 3'b001, 5'd12, 7'b0010011); idx = idx + 1;
        // 0x2C: slli x13, x2, 1         -> 0x0000_0000  边界：唯一的 1 被移出后结果为 0
        u_cpu.u_imem.mem[idx] = enc_i(12'h001, 5'd2, 3'b001, 5'd13, 7'b0010011); idx = idx + 1;
        // 0x30: slli x14, x1, 31        -> 0x8000_0000  边界：最大移位量 31
        u_cpu.u_imem.mem[idx] = enc_i(12'h01F, 5'd1, 3'b001, 5'd14, 7'b0010011); idx = idx + 1;
        // 0x34: slli x15, x10, 4        -> 0x5A55_A5A0  多 bit 左移，高位被截掉
        u_cpu.u_imem.mem[idx] = enc_i(12'h004, 5'd10, 3'b001, 5'd15, 7'b0010011); idx = idx + 1;

        // ---------------- sll（R 型，funct7=0000000，funct3=001） ----------------
        // 0x38: sll  x16, x1, x0        -> 0x0000_0001  边界：移位量 0 保持不变
        u_cpu.u_imem.mem[idx] = enc_r(7'b0000000, 5'd0, 5'd1, 3'b001, 5'd16); idx = idx + 1;
        // 0x3C: sll  x17, x3, x5        -> 0x0000_0010  边界：rs2=36 只取低 5 位=4
        u_cpu.u_imem.mem[idx] = enc_r(7'b0000000, 5'd5, 5'd3, 3'b001, 5'd17); idx = idx + 1;
        // 0x40: sll  x18, x1, x5        -> 0x0000_0010  边界：rs2=36 实际左移 4 位
        u_cpu.u_imem.mem[idx] = enc_r(7'b0000000, 5'd5, 5'd1, 3'b001, 5'd18); idx = idx + 1;
        // 0x44: sll  x19, x1, x6        -> 0x0000_0001  边界：rs2=32 低 5 位=0 保持不变
        u_cpu.u_imem.mem[idx] = enc_r(7'b0000000, 5'd6, 5'd1, 3'b001, 5'd19); idx = idx + 1;
        // 0x48: sll  x20, x1, x7        -> 0x0000_0002  高位全 1 的 rs2 仍只取低 5 位=1
        u_cpu.u_imem.mem[idx] = enc_r(7'b0000000, 5'd7, 5'd1, 3'b001, 5'd20); idx = idx + 1;
        // 0x4C: sll  x21, x2, x9        -> 0x0000_0000  0x8000_0000 << 31 最高位移出
        u_cpu.u_imem.mem[idx] = enc_r(7'b0000000, 5'd9, 5'd2, 3'b001, 5'd21); idx = idx + 1;
        // 0x50: sll  x22, x1, x9        -> 0x8000_0000  1 << 31
        u_cpu.u_imem.mem[idx] = enc_r(7'b0000000, 5'd9, 5'd1, 3'b001, 5'd22); idx = idx + 1;
        // 0x54: sll  x23, x10, x5       -> 0x5A55_A5A0  与 slli x15 结果应当一致
        u_cpu.u_imem.mem[idx] = enc_r(7'b0000000, 5'd5, 5'd10, 3'b001, 5'd23); idx = idx + 1;
        // 0x58: sll  x24, x10, x0       -> 0xA5A5_5A5A  多 bit 值移位 0 保持不变
        u_cpu.u_imem.mem[idx] = enc_r(7'b0000000, 5'd0, 5'd10, 3'b001, 5'd24); idx = idx + 1;
        // 0x5C: sll  x0, x1, x5         -> x0 必须仍为 0（rd=x0 写丢弃）
        u_cpu.u_imem.mem[idx] = enc_r(7'b0000000, 5'd5, 5'd1, 3'b001, 5'd0); idx = idx + 1;
        // 0x60: sll  x25, x11, x5       -> 0x0000_0010  链式：读回 slli 写入 x11 的结果再左移 4
        u_cpu.u_imem.mem[idx] = enc_r(7'b0000000, 5'd5, 5'd11, 3'b001, 5'd25); idx = idx + 1;
        // 0x64: sll  x26, x3, x6        -> 0x8000_0001  rs2=32 低 5 位=0，多 bit 值原样保持
        u_cpu.u_imem.mem[idx] = enc_r(7'b0000000, 5'd6, 5'd3, 3'b001, 5'd26); idx = idx + 1;

        // 0x68: ebreak 停机
        u_cpu.u_imem.mem[idx] = 32'h0010_0073; idx = idx + 1;
        // 0x6C: addi x27, x0, 99（停机后不应被执行，x27 应为 0）
        u_cpu.u_imem.mem[idx] = enc_i(12'h063, 5'd0, 3'b000, 5'd27, 7'b0010011); idx = idx + 1;

        rst_n = 1'b0;
        #22;
        rst_n = 1'b1;

        repeat (40) @(posedge clk);
        #1;

        chk_reg(5'd11, 32'h0000_0001, "slli_shamt0");
        chk_reg(5'd12, 32'h0000_0002, "slli_msb_drop");
        chk_reg(5'd13, 32'h0000_0000, "slli_msb_only");
        chk_reg(5'd14, 32'h8000_0000, "slli_shamt31");
        chk_reg(5'd15, 32'h5A55_A5A0, "slli_multi_bit");
        chk_reg(5'd16, 32'h0000_0001, "sll_shamt0");
        chk_reg(5'd17, 32'h0000_0010, "sll_rs2_36");
        chk_reg(5'd18, 32'h0000_0010, "sll_rs2_36_one");
        chk_reg(5'd19, 32'h0000_0001, "sll_rs2_32");
        chk_reg(5'd20, 32'h0000_0002, "sll_rs2_neg");
        chk_reg(5'd21, 32'h0000_0000, "sll_msb_sh31");
        chk_reg(5'd22, 32'h8000_0000, "sll_one_sh31");
        chk_reg(5'd23, 32'h5A55_A5A0, "sll_multi_bit");
        chk_reg(5'd24, 32'hA5A5_5A5A, "sll_shamt0_multi");
        chk_reg(5'd0,  32'h0000_0000, "sll_rd_x0");
        chk_reg(5'd25, 32'h0000_0010, "sll_chain");
        chk_reg(5'd26, 32'h8000_0001, "sll_rs2_32_multi");

        checks = checks + 1;
        if (u_cpu.u_regfile.regs[0] !== 32'h0000_0000) begin
            $display("FAIL [x0_still_zero]: x0=0x%08h", u_cpu.u_regfile.regs[0]);
            errors = errors + 1;
        end
        checks = checks + 1;
        if (u_cpu.u_regfile.regs[27] !== 32'h0000_0000) begin
            $display("FAIL [ebreak_skip]: x27=0x%08h", u_cpu.u_regfile.regs[27]);
            errors = errors + 1;
        end
        checks = checks + 1;
        if (pc !== 32'h0000_0068) begin
            $display("FAIL [ebreak_halt]: pc=0x%08h exp=0x00000068", pc);
            errors = errors + 1;
        end

        if (errors == 0)
            $display("=== tb_r2_05_sll_slli PASS: 0 error ===");
        else
            $display("=== tb_r2_05_sll_slli FAIL: %0d error ===", errors);
        $display("checks = %0d", checks);
        $finish;
    end

endmodule