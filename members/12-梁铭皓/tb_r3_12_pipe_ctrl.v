//==========================================================
// 文件名  : tb_r3_12_pipe_ctrl.v
// 模块名  : tb_r3_12_pipe_ctrl
// 功能    : 第三轮 12 号专项验证
//           1) bne/bltu/bgeu 三种循环各累加 1..10 = 55
//           2) flush_flag 次数精确等于命中控制转移次数
//           3) jal 调子程序 + jalr 返回
//           4) ra 返回地址立即前递 + jalr 奇数地址清零
// 说明    : 直接例化 cpu_pipe_top；纯 Verilog-2001
//==========================================================
`timescale 1ns / 1ps

module tb_r3_12_pipe_ctrl;
    reg         clk, rst_n;
    wire [31:0] pc, instr, alu_y, mem_addr, mem_wdata, mem_rdata, halt_pc;
    wire        mem_we, halted, stall_flag, flush_flag;
    integer     errors, cycles, flushes, stalls, idx;
    integer     n_bne, n_bltu, n_bgeu, n_jal, n_jalr_odd, n_jalr_ret;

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
                $display("FAIL [%0s]: got=0x%08h exp=0x%08h", tag, got, exp);
                errors = errors + 1;
            end else begin
                $display("PASS [%0s]: 0x%08h", tag, got);
            end
        end
    endtask

    initial begin
        $dumpfile("r3_12_pipe_ctrl.vcd");
        $dumpvars(0, tb_r3_12_pipe_ctrl);

        idx = 0;
        // ---------- 循环 1：bne，x1 = 1+...+10 = 55 ----------
        u_cpu.u_imem.mem[idx] = enc_i(12'd0,  5'd0, 3'b000, 5'd1, 7'b0010011); idx=idx+1; // 0x00
        u_cpu.u_imem.mem[idx] = enc_i(12'd1,  5'd0, 3'b000, 5'd2, 7'b0010011); idx=idx+1; // 0x04
        u_cpu.u_imem.mem[idx] = enc_i(12'd11, 5'd0, 3'b000, 5'd3, 7'b0010011); idx=idx+1; // 0x08
        u_cpu.u_imem.mem[idx] = enc_r(7'b0000000, 5'd2, 5'd1, 3'b000, 5'd1);   idx=idx+1; // 0x0C
        u_cpu.u_imem.mem[idx] = enc_i(12'd1,  5'd2, 3'b000, 5'd2, 7'b0010011); idx=idx+1; // 0x10
        u_cpu.u_imem.mem[idx] = 32'h0000_0013;                                 idx=idx+1; // 0x14 nop
        u_cpu.u_imem.mem[idx] = enc_b(13'h1FF4, 5'd3, 5'd2, 3'b001);           idx=idx+1; // 0x18 bne -12

        // ---------- 循环 2：bltu，x4 = 1+...+10 = 55 ----------
        u_cpu.u_imem.mem[idx] = enc_i(12'd0,  5'd0, 3'b000, 5'd4, 7'b0010011); idx=idx+1; // 0x1C
        u_cpu.u_imem.mem[idx] = enc_i(12'd1,  5'd0, 3'b000, 5'd2, 7'b0010011); idx=idx+1; // 0x20
        u_cpu.u_imem.mem[idx] = enc_r(7'b0000000, 5'd2, 5'd4, 3'b000, 5'd4);   idx=idx+1; // 0x24
        u_cpu.u_imem.mem[idx] = enc_i(12'd1,  5'd2, 3'b000, 5'd2, 7'b0010011); idx=idx+1; // 0x28
        u_cpu.u_imem.mem[idx] = 32'h0000_0013;                                 idx=idx+1; // 0x2C nop
        u_cpu.u_imem.mem[idx] = enc_b(13'h1FF4, 5'd3, 5'd2, 3'b110);           idx=idx+1; // 0x30 bltu -12

        // ---------- 循环 3：bgeu，x5 = 1+...+10 = 55（x5 复位即为 0） ----------
        u_cpu.u_imem.mem[idx] = enc_i(12'd10, 5'd0, 3'b000, 5'd3, 7'b0010011); idx=idx+1; // 0x34 x3=10
        u_cpu.u_imem.mem[idx] = enc_i(12'd1,  5'd0, 3'b000, 5'd2, 7'b0010011); idx=idx+1; // 0x38
        u_cpu.u_imem.mem[idx] = enc_r(7'b0000000, 5'd2, 5'd5, 3'b000, 5'd5);   idx=idx+1; // 0x3C
        u_cpu.u_imem.mem[idx] = enc_i(12'd1,  5'd2, 3'b000, 5'd2, 7'b0010011); idx=idx+1; // 0x40
        u_cpu.u_imem.mem[idx] = 32'h0000_0013;                                 idx=idx+1; // 0x44 nop
        u_cpu.u_imem.mem[idx] = enc_b(13'h1FF4, 5'd2, 5'd3, 3'b111);           idx=idx+1; // 0x48 bgeu x3,x2,-12（11 >= i）

        // ---------- jal 调子程序；返回地址 x9 = 0x50 ----------
        u_cpu.u_imem.mem[idx] = enc_j(21'h00010, 5'd9);                         idx=idx+1; // 0x4C jal +16 -> 0x5C
        u_cpu.u_imem.mem[idx] = enc_i(12'd42, 5'd0, 3'b000, 5'd12,7'b0010011); idx=idx+1; // 0x50 返回点：x12=42
        u_cpu.u_imem.mem[idx] = 32'h0010_0073;                                 idx=idx+1; // 0x54 ebreak
        u_cpu.u_imem.mem[idx] = 32'h0000_0013;                                 idx=idx+1; // 0x58 nop

        // ---------- 子程序 ----------
        u_cpu.u_imem.mem[idx] = enc_i(12'd4,  5'd9, 3'b000, 5'd10,7'b0010011); idx=idx+1; // 0x5C x10=x9+4，ra 立即前递
        u_cpu.u_imem.mem[idx] = enc_i(12'h06D,5'd0, 3'b000, 5'd11,7'b0010011); idx=idx+1; // 0x60 x11=0x6D（奇数）
        u_cpu.u_imem.mem[idx] = enc_i(12'd0,  5'd11,3'b000, 5'd0, 7'b1100111); idx=idx+1; // 0x64 jalr x0,0(x11) -> 0x6C
        u_cpu.u_imem.mem[idx] = enc_i(12'd99, 5'd0, 3'b000, 5'd13,7'b0010011); idx=idx+1; // 0x68 投机，应被冲刷
        u_cpu.u_imem.mem[idx] = enc_i(12'd0,  5'd9, 3'b000, 5'd0, 7'b1100111); idx=idx+1; // 0x6C jalr x0,0(x9) -> 0x50
        u_cpu.u_imem.mem[idx] = enc_i(12'd99, 5'd0, 3'b000, 5'd14,7'b0010011); idx=idx+1; // 0x70 投机，应被冲刷

        rst_n = 1'b0;
        #22;
        rst_n = 1'b1;

        errors = 0; cycles = 0; flushes = 0; stalls = 0;
        n_bne = 0; n_bltu = 0; n_bgeu = 0; n_jal = 0; n_jalr_odd = 0; n_jalr_ret = 0;

        while (cycles < 260 && !halted) begin
            @(posedge clk); #1;
            cycles = cycles + 1;
            if (stall_flag) stalls = stalls + 1;
            if (flush_flag) begin
                flushes = flushes + 1;
                $display("INFO flush #%0d at ex_pc=0x%08h target=0x%08h",
                         flushes, u_cpu.ex_pc, u_cpu.ex_jump_target);
                case (u_cpu.ex_pc)
                    32'h0000_0018: n_bne      = n_bne + 1;
                    32'h0000_0030: n_bltu     = n_bltu + 1;
                    32'h0000_0048: n_bgeu     = n_bgeu + 1;
                    32'h0000_004C: n_jal      = n_jal + 1;
                    32'h0000_0064: n_jalr_odd = n_jalr_odd + 1;
                    32'h0000_006C: n_jalr_ret = n_jalr_ret + 1;
                    default: begin
                        $display("FAIL [unexpected_flush_pc]: 0x%08h", u_cpu.ex_pc);
                        errors = errors + 1;
                    end
                endcase
            end
        end

        $display("INFO cycles=%0d stalls=%0d flushes=%0d halt_pc=0x%08h",
                 cycles, stalls, flushes, halt_pc);
        $display("INFO flush_split bne=%0d bltu=%0d bgeu=%0d jal=%0d jalr_odd=%0d jalr_ret=%0d",
                 n_bne, n_bltu, n_bgeu, n_jal, n_jalr_odd, n_jalr_ret);

        chk(u_cpu.u_regfile.regs[1],  32'd55,        "loop_bne_sum_1_to_10");
        chk(u_cpu.u_regfile.regs[4],  32'd55,        "loop_bltu_sum_1_to_10");
        chk(u_cpu.u_regfile.regs[5],  32'd55,        "loop_bgeu_sum_1_to_10");
        chk(u_cpu.u_regfile.regs[2],  32'd11,        "loop_counter_final_11");
        chk(u_cpu.u_regfile.regs[9],  32'h0000_0050, "jal_link_address");
        chk(u_cpu.u_regfile.regs[10], 32'h0000_0054, "ra_immediate_forwarding");
        chk(u_cpu.u_regfile.regs[11], 32'h0000_006D, "odd_target_pointer");
        chk(u_cpu.u_regfile.regs[12], 32'd42,        "jalr_return_to_main");
        chk(u_cpu.u_regfile.regs[13], 32'd0,         "squash_after_odd_jalr");
        chk(u_cpu.u_regfile.regs[14], 32'd0,         "squash_after_return_jalr");
        chk(halt_pc,                   32'h0000_0054, "halt_pc_exact");
        chk(flushes, 32'd30, "flush_count_exact_30");
        chk(n_bne,      32'd9, "bne_taken_count_9");
        chk(n_bltu,     32'd9, "bltu_taken_count_9");
        chk(n_bgeu,     32'd9, "bgeu_taken_count_9");
        chk(n_jal,      32'd1, "jal_count_1");
        chk(n_jalr_odd, 32'd1, "jalr_odd_count_1");
        chk(n_jalr_ret, 32'd1, "jalr_return_count_1");

        if (errors == 0)
            $display("=== tb_r3_12_pipe_ctrl PASS: 0 error ===");
        else
            $display("=== tb_r3_12_pipe_ctrl FAIL: %0d error ===", errors);
        $finish;
    end
endmodule
