//==========================================================
// 文件名  : tb_r2_02_lui_auipc.v
// 模块名  : tb_r2_02_lui_auipc
// 功能    : 第二轮自检整机 testbench（直接例化 cpu_top）
//           覆盖 lui 高 20 位加载、低 12 位清零、lui+addi 拼 32 位常数、
//           auipc 在非零 PC 处 PC+imm、零/高位立即数、rd=x0 不写回
// 作者    : 段俊俊（02）
// 日期    : 2026-12-21
// 底座    : main b058145（v2.1 完整 RV32IM，cpu_top 端口与 v2.0 兼容）
// 说明    : 程序在与本文件同源的 r2_02_lui_auipc.s/.hex 中逐条列出，
//           tb 内用 enc_u/enc_i 现场编码灌入 imem，不依赖文件路径。
//==========================================================
`timescale 1ns / 1ps

module tb_r2_02_lui_auipc;

    reg clk;
    reg rst_n;

    wire [31:0] pc;
    wire [31:0] instr;
    wire [31:0] alu_y;
    wire        mem_we;
    wire [31:0] mem_addr;
    wire [31:0] mem_wdata;
    wire [31:0] mem_rdata;

    integer errors;
    integer retired;
    integer halt_hold;
    integer mem_writes;
    integer hits [0:8];
    integer k;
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

    function [31:0] enc_u;
        input [19:0] imm20;
        input [4:0]  rd;
        input [6:0]  op;
        enc_u = {imm20, rd, op};
    endfunction

    function [31:0] enc_i;
        input [11:0] imm;
        input [4:0]  rs1;
        input [2:0]  f3;
        input [4:0]  rd;
        input [6:0]  op;
        enc_i = {imm, rs1, f3, rd, op};
    endfunction

    // 严格比较（!==），避免 X/Z 被当成通过
    task chk32;
        input [255:0] tag;
        input [31:0]  got;
        input [31:0]  exp;
        begin
            if (got !== exp) begin
                errors = errors + 1;
                $display("FAIL [%0s]: got=0x%08h exp=0x%08h", tag, got, exp);
            end
        end
    endtask

    task chk1;
        input [255:0] tag;
        input         got;
        input         exp;
        begin
            if (got !== exp) begin
                errors = errors + 1;
                $display("FAIL [%0s]: got=%b exp=%b", tag, got, exp);
            end
        end
    endtask

    // 在指令执行的上升沿（寄存器更新前）探测 decoder 控制字与 U 型数据通路
    task probe_u;
        input [255:0] tag;
        input         is_auipc;
        input [31:0]  exp_imm;
        input [31:0]  exp_y;
        reg   [1:0]   exp_a_sel;
        reg   [31:0]  exp_a;
        begin
            exp_a_sel = is_auipc ? 2'b01 : 2'b10;
            exp_a     = is_auipc ? pc : 32'd0;

            if (u_cpu.reg_we    !== 1'b1)   begin errors = errors + 1; $display("FAIL [%0s] reg_we=%b exp=1", tag, u_cpu.reg_we); end
            if (u_cpu.mem_we    !== 1'b0)   begin errors = errors + 1; $display("FAIL [%0s] mem_we=%b exp=0", tag, u_cpu.mem_we); end
            if (u_cpu.wb_sel    !== 2'b00)  begin errors = errors + 1; $display("FAIL [%0s] wb_sel=%b exp=00", tag, u_cpu.wb_sel); end
            if (u_cpu.imm_sel   !== 3'b100) begin errors = errors + 1; $display("FAIL [%0s] imm_sel=%b exp=100", tag, u_cpu.imm_sel); end
            if (u_cpu.alu_op    !== 4'b0000) begin errors = errors + 1; $display("FAIL [%0s] alu_op=%b exp=0000", tag, u_cpu.alu_op); end
            if (u_cpu.alu_a_sel !== exp_a_sel) begin errors = errors + 1; $display("FAIL [%0s] alu_a_sel=%b exp=%b", tag, u_cpu.alu_a_sel, exp_a_sel); end
            if (u_cpu.alu_b_sel !== 1'b1)   begin errors = errors + 1; $display("FAIL [%0s] alu_b_sel=%b exp=1", tag, u_cpu.alu_b_sel); end
            if (u_cpu.branch_op !== 3'b000) begin errors = errors + 1; $display("FAIL [%0s] branch_op=%b exp=000", tag, u_cpu.branch_op); end
            if (u_cpu.jump      !== 2'b00)  begin errors = errors + 1; $display("FAIL [%0s] jump=%b exp=00", tag, u_cpu.jump); end
            if (u_cpu.mem_op    !== 3'b010) begin errors = errors + 1; $display("FAIL [%0s] mem_op=%b exp=010", tag, u_cpu.mem_op); end
            if (u_cpu.mul_op    !== 3'b000) begin errors = errors + 1; $display("FAIL [%0s] mul_op=%b exp=000", tag, u_cpu.mul_op); end
            if (u_cpu.halt      !== 1'b0)   begin errors = errors + 1; $display("FAIL [%0s] halt=%b exp=0", tag, u_cpu.halt); end

            if (u_cpu.imm    !== exp_imm) begin errors = errors + 1; $display("FAIL [%0s] imm=0x%08h exp=0x%08h", tag, u_cpu.imm, exp_imm); end
            if (u_cpu.alu_a  !== exp_a)   begin errors = errors + 1; $display("FAIL [%0s] alu_a=0x%08h exp=0x%08h", tag, u_cpu.alu_a, exp_a); end
            if (u_cpu.alu_b  !== exp_imm) begin errors = errors + 1; $display("FAIL [%0s] alu_b=0x%08h exp=0x%08h", tag, u_cpu.alu_b, exp_imm); end
            if (u_cpu.alu_y  !== exp_y)   begin errors = errors + 1; $display("FAIL [%0s] alu_y=0x%08h exp=0x%08h", tag, u_cpu.alu_y, exp_y); end
            if (u_cpu.wdata  !== exp_y)   begin errors = errors + 1; $display("FAIL [%0s] wdata=0x%08h exp=0x%08h", tag, u_cpu.wdata, exp_y); end
            if (u_cpu.pc_sel !== 1'b0)    begin errors = errors + 1; $display("FAIL [%0s] pc_sel=%b exp=0", tag, u_cpu.pc_sel); end
            if (u_cpu.pc_next !== (pc + 32'd4)) begin errors = errors + 1; $display("FAIL [%0s] pc_next=0x%08h exp=0x%08h", tag, u_cpu.pc_next, pc + 32'd4); end

            $display("PROBE pc=0x%08h instr=0x%08h %0s | reg_we=%b mem_we=%b wb_sel=%b imm_sel=%b alu_op=%b alu_a_sel=%b alu_b_sel=%b branch_op=%b jump=%b mem_op=%b mul_op=%b halt=%b | imm=0x%08h alu_a=0x%08h alu_b=0x%08h alu_y=0x%08h wdata=0x%08h pc_next=0x%08h",
                     pc, instr, tag,
                     u_cpu.reg_we, u_cpu.mem_we, u_cpu.wb_sel, u_cpu.imm_sel, u_cpu.alu_op,
                     u_cpu.alu_a_sel, u_cpu.alu_b_sel, u_cpu.branch_op, u_cpu.jump,
                     u_cpu.mem_op, u_cpu.mul_op, u_cpu.halt,
                     u_cpu.imm, u_cpu.alu_a, u_cpu.alu_b, u_cpu.alu_y, u_cpu.wdata, u_cpu.pc_next);
        end
    endtask

    // 逐条指令探测：只有程序里真实出现的 PC 才允许执行
    always @(posedge clk) begin
        if (rst_n) begin
            if (mem_we === 1'b1) begin
                mem_writes = mem_writes + 1;
            end
            if (u_cpu.halt === 1'b1) begin
                halt_hold = halt_hold + 1;
            end else begin
                retired = retired + 1;
                case (pc)
                    32'h0000_0000: begin hits[0] = hits[0] + 1; probe_u("lui x1@0x00",    1'b0, 32'h8000_0000, 32'h8000_0000); end
                    32'h0000_0004: begin end // addi x2,x1,0x123（配合测 lui+addi）
                    32'h0000_0008: begin hits[1] = hits[1] + 1; probe_u("auipc x3@0x08",  1'b1, 32'h0000_1000, 32'h0000_1008); end
                    32'h0000_000C: begin hits[2] = hits[2] + 1; probe_u("lui x4@0x0c",    1'b0, 32'h1234_5000, 32'h1234_5000); end
                    32'h0000_0010: begin end // addi x4,x4,0x678（配合拼 0x12345678）
                    32'h0000_0014: begin hits[3] = hits[3] + 1; probe_u("auipc x5@0x14",  1'b1, 32'h0000_2000, 32'h0000_2014); end
                    32'h0000_0018: begin hits[4] = hits[4] + 1; probe_u("auipc x6@0x18",  1'b1, 32'h0000_0000, 32'h0000_0018); end
                    32'h0000_001C: begin hits[5] = hits[5] + 1; probe_u("auipc x7@0x1c",  1'b1, 32'h8000_0000, 32'h8000_001C); end
                    32'h0000_0020: begin hits[6] = hits[6] + 1; probe_u("auipc x0@0x20",  1'b1, 32'h1234_5000, 32'h1234_5020); end
                    32'h0000_0024: begin hits[7] = hits[7] + 1; probe_u("lui x8@0x24",    1'b0, 32'hFFFF_F000, 32'hFFFF_F000); end
                    32'h0000_0028: begin hits[8] = hits[8] + 1; probe_u("auipc x9@0x28",  1'b1, 32'hFFFF_F000, 32'hFFFF_F028); end
                    default: begin
                        errors = errors + 1;
                        $display("FAIL [unexpected_pc]: pc=0x%08h instr=0x%08h retired=%0d", pc, instr, retired);
                    end
                endcase
            end
        end
    end

    initial begin
        rst_n      = 1'b0;
        errors     = 0;
        retired    = 0;
        halt_hold  = 0;
        mem_writes = 0;
        for (k = 0; k < 9; k = k + 1) begin
            hits[k] = 0;
        end

        // 等 imem 自带的 NOP 初始化完成后再灌程序，避免两个 initial 的竞争。
        // 程序与 r2_02_lui_auipc.hex 逐条一致；现场编码不依赖中文目录路径。
        #1;
        idx = 0;
        // 0x00: 800000b7  lui   x1, 0x80000    -> x1 = 0x8000_0000
        u_cpu.u_imem.mem[idx] = enc_u(20'h80000, 5'd1, 7'b0110111); idx = idx + 1;
        // 0x04: 12308113  addi  x2, x1, 0x123  -> x2 = 0x8000_0123
        u_cpu.u_imem.mem[idx] = enc_i(12'h123, 5'd1, 3'b000, 5'd2, 7'b0010011); idx = idx + 1;
        // 0x08: 00001197  auipc x3, 0x1        -> x3 = 0x0000_1008
        u_cpu.u_imem.mem[idx] = enc_u(20'h00001, 5'd3, 7'b0010111); idx = idx + 1;
        // 0x0c: 12345237  lui   x4, 0x12345    -> x4 = 0x1234_5000
        u_cpu.u_imem.mem[idx] = enc_u(20'h12345, 5'd4, 7'b0110111); idx = idx + 1;
        // 0x10: 67820213  addi  x4, x4, 0x678  -> x4 = 0x1234_5678
        u_cpu.u_imem.mem[idx] = enc_i(12'h678, 5'd4, 3'b000, 5'd4, 7'b0010011); idx = idx + 1;
        // 0x14: 00002297  auipc x5, 0x2        -> x5 = 0x0000_2014
        u_cpu.u_imem.mem[idx] = enc_u(20'h00002, 5'd5, 7'b0010111); idx = idx + 1;
        // 0x18: 00000317  auipc x6, 0          -> x6 = 0x0000_0018
        u_cpu.u_imem.mem[idx] = enc_u(20'h00000, 5'd6, 7'b0010111); idx = idx + 1;
        // 0x1c: 80000397  auipc x7, 0x80000    -> x7 = 0x8000_001c
        u_cpu.u_imem.mem[idx] = enc_u(20'h80000, 5'd7, 7'b0010111); idx = idx + 1;
        // 0x20: 12345017  auipc x0, 0x12345    -> x0 仍为 0
        u_cpu.u_imem.mem[idx] = enc_u(20'h12345, 5'd0, 7'b0010111); idx = idx + 1;
        // 0x24: fffff437  lui   x8, 0xFFFFF    -> x8 = 0xffff_f000
        u_cpu.u_imem.mem[idx] = enc_u(20'hFFFFF, 5'd8, 7'b0110111); idx = idx + 1;
        // 0x28: fffff497  auipc x9, 0xFFFFF    -> x9 = 0xffff_f028
        u_cpu.u_imem.mem[idx] = enc_u(20'hFFFFF, 5'd9, 7'b0010111); idx = idx + 1;
        // 0x2c: 00100073  ebreak               -> halt，PC 冻结
        u_cpu.u_imem.mem[idx] = 32'h0010_0073; idx = idx + 1;
        // 0x30: 06300593  addi  x11, x0, 99    -> canary，不应执行
        u_cpu.u_imem.mem[idx] = enc_i(12'h063, 5'd0, 3'b000, 5'd11, 7'b0010011); idx = idx + 1;
        $display("LOAD %0d words -> imem[0..%0d] (inline enc_u/enc_i)", idx, idx - 1);

        #11; // t=12ns：在时钟低电平期间释放复位，下一上升沿从 PC=0 开始
        rst_n = 1'b1;

        // 12 条指令含 ebreak，重复等 40 拍足以跑完并对停机冻结观察二十多拍
        repeat (40) @(posedge clk);
        #1;

        // 寄存器终值：9 条 U 型 + lui/addi 拼常数 + x0 保护
        chk32("x0 stays 0",         u_cpu.u_regfile.regs[0],  32'h0000_0000);
        chk32("x1=lui 0x80000",     u_cpu.u_regfile.regs[1],  32'h8000_0000);
        chk32("x2=lui+addi",        u_cpu.u_regfile.regs[2],  32'h8000_0123);
        chk32("x3=auipc@0x08+0x1000", u_cpu.u_regfile.regs[3], 32'h0000_1008);
        chk32("x4=lui+addi 32bit",  u_cpu.u_regfile.regs[4],  32'h1234_5678);
        chk32("x5=auipc@0x14+0x2000", u_cpu.u_regfile.regs[5], 32'h0000_2014);
        chk32("x6=auipc imm0",      u_cpu.u_regfile.regs[6],  32'h0000_0018);
        chk32("x7=auipc 0x80000",   u_cpu.u_regfile.regs[7],  32'h8000_001C);
        chk32("x8=lui 0xFFFFF",     u_cpu.u_regfile.regs[8],  32'hFFFF_F000);
        chk32("x9=auipc 0xFFFFF",   u_cpu.u_regfile.regs[9],  32'hFFFF_F028);
        chk32("x10 unused=0",       u_cpu.u_regfile.regs[10], 32'h0000_0000);
        chk32("x11 canary skip",    u_cpu.u_regfile.regs[11], 32'h0000_0000);
        chk32("x31 untouched=0",    u_cpu.u_regfile.regs[31], 32'h0000_0000);

        // 停机与路径检查
        chk32("pc=ebreak 0x2c",     pc,                        32'h0000_002C);
        chk1 ("halt=1",             u_cpu.halt,                1'b1);
        chk32("ebreak instr",       instr,                     32'h0010_0073);
        if (retired !== 11) begin
            errors = errors + 1;
            $display("FAIL [retired]: got=%0d exp=11", retired);
        end
        if (halt_hold < 2) begin
            errors = errors + 1;
            $display("FAIL [halt_hold]: got=%0d exp>=2", halt_hold);
        end
        if (mem_writes !== 0) begin
            errors = errors + 1;
            $display("FAIL [mem_writes]: got=%0d exp=0", mem_writes);
        end

        // 9 个 U 型探针点必须各命中恰好一次
        for (k = 0; k < 9; k = k + 1) begin
            if (hits[k] !== 1) begin
                errors = errors + 1;
                $display("FAIL [probe hit %0d]: got=%0d exp=1", k, hits[k]);
            end
        end

        $display("SUMMARY retired=%0d halt_hold_cycles=%0d mem_writes=%0d probe_hits=9/9", retired, halt_hold, mem_writes);
        $display("--------------------------------------------------");
        if (errors == 0)
            $display("=== tb_r2_02_lui_auipc PASS: 0 error ===");
        else
            $display("=== tb_r2_02_lui_auipc FAIL: %0d error ===", errors);
        $finish;
    end

endmodule
