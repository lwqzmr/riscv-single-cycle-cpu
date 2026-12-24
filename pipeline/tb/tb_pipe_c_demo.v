//==========================================================
// 文件名  : tb_pipe_c_demo.v
// 功能    : 在 5 级流水线上运行与单周期完全相同的 C 冒泡排序 + poly(9,7)=66 程序
//           直接与单周期 133 拍对比（统计总拍数、停顿拍、冲刷拍、等效 CPI）
//==========================================================
`timescale 1ns / 1ps

module tb_pipe_c_demo;
    reg         clk, rst_n;
    wire [31:0] pc, instr, alu_y, mem_addr, mem_wdata, mem_rdata, halt_pc;
    wire        mem_we, halted, stall_flag, flush_flag;
    integer     errors, cycles, stalls, flushes, idx;

    cpu_pipe_top u_cpu (
        .clk        (clk),
        .rst_n      (rst_n),
        .pc         (pc),
        .instr      (instr),
        .alu_y      (alu_y),
        .mem_we     (mem_we),
        .mem_addr   (mem_addr),
        .mem_wdata  (mem_wdata),
        .mem_rdata  (mem_rdata),
        .halted     (halted),
        .halt_pc    (halt_pc),
        .stall_flag (stall_flag),
        .flush_flag (flush_flag)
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
    function [31:0] enc_s;
        input [11:0] imm; input [4:0] rs2, rs1; input [2:0] f3;
        enc_s = {imm[11:5], rs2, rs1, f3, imm[4:0], 7'b0100011};
    endfunction
    function [31:0] enc_b;
        input [12:0] imm; input [4:0] rs2, rs1; input [2:0] f3;
        enc_b = {imm[12], imm[10:5], rs2, rs1, f3, imm[4:1], imm[11], 7'b1100011};
    endfunction
    function [31:0] enc_j;
        input [20:0] imm; input [4:0] rd;
        enc_j = {imm[20], imm[10:1], imm[11], imm[19:12], rd, 7'b1101111};
    endfunction

    task chk;
        input [31:0] got, exp;
        input [191:0] tag;
        begin
            if (got !== exp) begin
                $display("FAIL [%0s]: got=0x%08h (%0d) exp=0x%08h (%0d)", tag, got, $signed(got), exp, $signed(exp));
                errors = errors + 1;
            end else begin
                $display("PASS [%0s]: 0x%08h (%0d)", tag, got, $signed(got));
            end
        end
    endtask

    localparam X0=5'd0, RA=5'd1, SP=5'd2;
    localparam A0=5'd10, A1=5'd11;
    localparam T0=5'd5, T1=5'd6, T2=5'd7, T3=5'd28, T4=5'd29, T5=5'd30, T6=5'd31;

    initial begin
        errors = 0; idx = 0;
        u_cpu.u_imem.mem[idx] = enc_i(12'h3FC, X0, 3'b000, SP, 7'b0010011); idx=idx+1;
        u_cpu.u_imem.mem[idx] = enc_i(12'd9,   X0, 3'b000, T0, 7'b0010011); idx=idx+1;
        u_cpu.u_imem.mem[idx] = enc_s(12'd0,   T0, X0, 3'b010);             idx=idx+1;
        u_cpu.u_imem.mem[idx] = enc_i(-12'd3,  X0, 3'b000, T0, 7'b0010011); idx=idx+1;
        u_cpu.u_imem.mem[idx] = enc_s(12'd4,   T0, X0, 3'b010);             idx=idx+1;
        u_cpu.u_imem.mem[idx] = enc_i(12'd7,   X0, 3'b000, T0, 7'b0010011); idx=idx+1;
        u_cpu.u_imem.mem[idx] = enc_s(12'd8,   T0, X0, 3'b010);             idx=idx+1;
        u_cpu.u_imem.mem[idx] = enc_i(12'd1,   X0, 3'b000, T0, 7'b0010011); idx=idx+1;
        u_cpu.u_imem.mem[idx] = enc_s(12'd12,  T0, X0, 3'b010);             idx=idx+1;
        u_cpu.u_imem.mem[idx] = enc_i(12'd5,   X0, 3'b000, T0, 7'b0010011); idx=idx+1;
        u_cpu.u_imem.mem[idx] = enc_s(12'd16,  T0, X0, 3'b010);             idx=idx+1;

        u_cpu.u_imem.mem[idx] = enc_i(12'd0,   X0, 3'b000, T0, 7'b0010011); idx=idx+1;
        u_cpu.u_imem.mem[idx] = enc_i(12'd4,   X0, 3'b000, T6, 7'b0010011); idx=idx+1;
        u_cpu.u_imem.mem[idx] = enc_b(13'd64,  T6, T0, 3'b101);             idx=idx+1;
        u_cpu.u_imem.mem[idx] = enc_i(12'd0,   X0, 3'b000, T1, 7'b0010011); idx=idx+1;
        u_cpu.u_imem.mem[idx] = enc_r(7'b0100000, T0, T6, 3'b000, T5);      idx=idx+1;
        u_cpu.u_imem.mem[idx] = enc_b(13'd44,  T5, T1, 3'b101);             idx=idx+1;
        u_cpu.u_imem.mem[idx] = enc_i(12'd2,   T1, 3'b001, T2, 7'b0010011); idx=idx+1;
        u_cpu.u_imem.mem[idx] = enc_i(12'd0,   T2, 3'b010, T3, 7'b0000011); idx=idx+1;
        u_cpu.u_imem.mem[idx] = enc_i(12'd4,   T2, 3'b010, T4, 7'b0000011); idx=idx+1;
        u_cpu.u_imem.mem[idx] = enc_b(13'd12,  T3, T4, 3'b101);             idx=idx+1;
        u_cpu.u_imem.mem[idx] = enc_s(12'd0,   T4, T2, 3'b010);             idx=idx+1;
        u_cpu.u_imem.mem[idx] = enc_s(12'd4,   T3, T2, 3'b010);             idx=idx+1;
        u_cpu.u_imem.mem[idx] = enc_i(12'd1,   T1, 3'b000, T1, 7'b0010011); idx=idx+1;
        u_cpu.u_imem.mem[idx] = enc_j(-21'd32, X0);                         idx=idx+1;
        u_cpu.u_imem.mem[idx] = 32'h0000_0013;                              idx=idx+1;
        u_cpu.u_imem.mem[idx] = 32'h0000_0013;                              idx=idx+1;
        u_cpu.u_imem.mem[idx] = enc_i(12'd1,   T0, 3'b000, T0, 7'b0010011); idx=idx+1;
        u_cpu.u_imem.mem[idx] = enc_j(-21'd60, X0);                         idx=idx+1;

        u_cpu.u_imem.mem[idx] = enc_i(12'd16,  X0, 3'b010, A0, 7'b0000011); idx=idx+1;
        u_cpu.u_imem.mem[idx] = enc_i(12'd12,  X0, 3'b010, A1, 7'b0000011); idx=idx+1;
        u_cpu.u_imem.mem[idx] = enc_j(21'd12,  RA);                         idx=idx+1;
        u_cpu.u_imem.mem[idx] = enc_s(12'd20,  A0, X0, 3'b010);             idx=idx+1;
        u_cpu.u_imem.mem[idx] = 32'h0010_0073;                              idx=idx+1;

        u_cpu.u_imem.mem[idx] = enc_i(-12'd4,  SP, 3'b000, SP, 7'b0010011); idx=idx+1;
        u_cpu.u_imem.mem[idx] = enc_s(12'd0,   RA, SP, 3'b010);             idx=idx+1;
        u_cpu.u_imem.mem[idx] = enc_r(7'b0000001, A1, A0, 3'b000, T0);      idx=idx+1;
        u_cpu.u_imem.mem[idx] = enc_i(12'd3,   X0, 3'b000, T1, 7'b0010011); idx=idx+1;
        u_cpu.u_imem.mem[idx] = enc_r(7'b0000001, T1, A0, 3'b100, T2);      idx=idx+1;
        u_cpu.u_imem.mem[idx] = enc_r(7'b0000000, T2, T0, 3'b000, A0);      idx=idx+1;
        u_cpu.u_imem.mem[idx] = enc_i(12'd0,   SP, 3'b010, RA, 7'b0000011); idx=idx+1;
        u_cpu.u_imem.mem[idx] = enc_i(12'd4,   SP, 3'b000, SP, 7'b0010011); idx=idx+1;
        u_cpu.u_imem.mem[idx] = enc_i(12'd0,   RA, 3'b000, X0, 7'b1100111); idx=idx+1;

        rst_n = 1'b0;
        #22;
        rst_n = 1'b1;

        cycles = 0; stalls = 0; flushes = 0;
        while (cycles < 400 && !halted) begin
            @(posedge clk); #1;
            cycles = cycles + 1;
            if (stall_flag) stalls  = stalls + 1;
            if (flush_flag) flushes = flushes + 1;
        end

        $display("Pipeline C-demo: %0d cycles (stalls=%0d, flushes=%0d, halt_pc=0x%08h)",
                 cycles, stalls, flushes, halt_pc);
        chk(u_cpu.u_dmem.mem[0], -32'd3, "arr[0]_sorted");
        chk(u_cpu.u_dmem.mem[1],  32'd1, "arr[1]_sorted");
        chk(u_cpu.u_dmem.mem[2],  32'd5, "arr[2]_sorted");
        chk(u_cpu.u_dmem.mem[3],  32'd7, "arr[3]_sorted");
        chk(u_cpu.u_dmem.mem[4],  32'd9, "arr[4]_sorted");
        chk(u_cpu.u_dmem.mem[5],  32'd66, "poly(9,7)_return_val");
        chk(u_cpu.u_regfile.regs[A0], 32'd66, "a0_return_reg");
        chk(u_cpu.u_regfile.regs[SP], 32'h3FC, "sp_balanced");
        chk(halt_pc, 32'h0000_0084, "halted_at_ebreak");

        if (errors == 0)
            $display("=== tb_pipe_c_demo PASS: 0 error ===");
        else
            $display("=== tb_pipe_c_demo FAIL: %0d error ===", errors);
        $finish;
    end
endmodule
