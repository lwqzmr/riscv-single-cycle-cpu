// ============================================================================
// 文件名   : tb_r3_08_pipe_mem.v
// 模块名   : tb_r3_08_pipe_mem
// 功能描述 : 直接例化流水线顶层 cpu_pipe_top 的自检测试台
//            覆盖：① addi->sw ALU结果前递；② lw->sw Load-Use停顿+前递；
//                  ③ sb/sh 后紧跟同址 lb/lbu/lh/lhu 读写
// 作者     : 常博涵（08号）
// 日期     : 2026-12-27
// ============================================================================
`timescale 1ns / 1ps

module tb_r3_08_pipe_mem;

    reg         clk;
    reg         rst_n;

    wire [31:0] pc;
    wire [31:0] instr;
    wire [31:0] alu_y;
    wire        mem_we;
    wire [31:0] mem_addr;
    wire [31:0] mem_wdata;
    wire [31:0] mem_rdata;
    wire        halted;
    wire [31:0] halt_pc;
    wire        stall_flag;
    wire        flush_flag;

    integer error_cnt;
    integer stall_cnt;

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

    initial begin
        clk = 0;
        forever #5 clk = ~clk;
    end

    always @(posedge clk) begin
        if (rst_n && stall_flag)
            stall_cnt <= stall_cnt + 1;
    end

    task check_word;
        input [31:0] byte_addr;
        input [31:0] expected;
        input [255:0] name;
        begin
            if (u_cpu.u_dmem.mem[byte_addr[9:2]] !== expected) begin
                $display("ERROR: %0s addr=%h expected=%h got=%h",
                         name, byte_addr, expected, u_cpu.u_dmem.mem[byte_addr[9:2]]);
                error_cnt = error_cnt + 1;
            end else begin
                $display("PASS: %0s addr=%h = %h", name, byte_addr, expected);
            end
        end
    endtask

    initial begin
        $dumpfile("r3_wave.vcd");
        $dumpvars(0, tb_r3_08_pipe_mem);

        error_cnt = 0;
        stall_cnt = 0;
        rst_n = 0;

        // 等 imem 的 initial 清零完成后再写入测试程序，避免时间0竞争
        #1;
        u_cpu.u_imem.mem[0]  = 32'h05A00093; // addi x1, x0, 0x5A
        u_cpu.u_imem.mem[1]  = 32'h00102023; // sw   x1, 0(x0)        场景1
        u_cpu.u_imem.mem[2]  = 32'h00002103; // lw   x2, 0(x0)
        u_cpu.u_imem.mem[3]  = 32'h00202223; // sw   x2, 4(x0)        场景2
        u_cpu.u_imem.mem[4]  = 32'h112231B7; // lui  x3, 0x11223
        u_cpu.u_imem.mem[5]  = 32'h34418193; // addi x3, x3, 0x344 -> 0x11223344
        u_cpu.u_imem.mem[6]  = 32'h00302423; // sw   x3, 8(x0)
        u_cpu.u_imem.mem[7]  = 32'h0AA00213; // addi x4, x0, 0xAA
        u_cpu.u_imem.mem[8]  = 32'h004004A3; // sb   x4, 9(x0)        场景3
        u_cpu.u_imem.mem[9]  = 32'h00900283; // lb   x5, 9(x0)
        u_cpu.u_imem.mem[10] = 32'h00904303; // lbu  x6, 9(x0)
        u_cpu.u_imem.mem[11] = 32'h000083B7; // lui  x7, 0x8
        u_cpu.u_imem.mem[12] = 32'h00701623; // sh   x7, 12(x0)
        u_cpu.u_imem.mem[13] = 32'h00C01403; // lh   x8, 12(x0)
        u_cpu.u_imem.mem[14] = 32'h00C05483; // lhu  x9, 12(x0)
        u_cpu.u_imem.mem[15] = 32'h00502823; // sw   x5, 16(x0)
        u_cpu.u_imem.mem[16] = 32'h00602A23; // sw   x6, 20(x0)
        u_cpu.u_imem.mem[17] = 32'h00802C23; // sw   x8, 24(x0)
        u_cpu.u_imem.mem[18] = 32'h00902E23; // sw   x9, 28(x0)
        u_cpu.u_imem.mem[19] = 32'h0000006F; // jal  x0, 0

        #19;
        rst_n = 1;

        // 等停机或最多 200 周期
        fork
            begin
                wait (halted === 1'b1);
            end
            begin
                repeat (200) @(posedge clk);
                $display("WARNING: timeout waiting for halted");
            end
        join_any
        disable fork;
        @(posedge clk);
        #1;

        check_word(32'h0000_0000, 32'h0000_005A, "Scene1 addi->sw fwd mem[0]");
        check_word(32'h0000_0004, 32'h0000_005A, "Scene2 lw->sw load-use mem[4]");
        check_word(32'h0000_0008, 32'h1122_AA44, "Scene3 sb same-word mem[8]");
        check_word(32'h0000_0010, 32'hFFFF_FFAA, "Scene3 lb sign ext mem[16]");
        check_word(32'h0000_0014, 32'h0000_00AA, "Scene3 lbu zero ext mem[20]");
        check_word(32'h0000_0018, 32'hFFFF_8000, "Scene3 lh sign ext mem[24]");
        check_word(32'h0000_001C, 32'h0000_8000, "Scene3 lhu zero ext mem[28]");

        if (stall_cnt == 0) begin
            $display("ERROR: Load-Use stall_flag never asserted!");
            error_cnt = error_cnt + 1;
        end else begin
            $display("PASS: Load-Use stall observed (stall_cnt = %0d)", stall_cnt);
        end

        if (error_cnt == 0)
            $display("=== tb_r3_08_pipe_mem PASS: 0 error ===");
        else
            $display("=== tb_r3_08_pipe_mem FAIL: %0d error ===", error_cnt);

        $finish;
    end

endmodule