//==========================================================
// 文件名  : tb_cpu_w4_full.v
// 模块名  : tb_cpu_w4_full
// 功能    : 全指令回归：10 条指令 + 分支命中/不命中 + jal 两条路径
// 作者    : 员工四（独立全流程）
// 日期    : 2026-12-01
// 判据    : 见 prog/w4_full.s 文件头，14 个寄存器 + 7 个内存字
//==========================================================
`timescale 1ns / 1ps

module tb_cpu_w4_full;

    reg clk;
    reg rst_n;

    wire [31:0] pc;
    wire [31:0] instr;
    wire [31:0] alu_y;
    wire        mem_we;
    wire [31:0] mem_addr;
    wire [31:0] mem_wdata;
    wire [31:0] mem_rdata;

    integer err_cnt;

    cpu_top u_cpu_top (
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

    task check_reg;
        input [4:0]  idx;
        input [31:0] exp;
        begin
            if (u_cpu_top.u_regfile.regs[idx] !== exp) begin
                $display("FAIL: x%0d = 0x%08X, exp 0x%08X", idx, u_cpu_top.u_regfile.regs[idx], exp);
                err_cnt = err_cnt + 1;
            end else begin
                $display("PASS: x%0d = 0x%08X", idx, u_cpu_top.u_regfile.regs[idx]);
            end
        end
    endtask

    task check_mem;
        input [5:0]  idx;
        input [31:0] exp;
        begin
            if (u_cpu_top.u_dmem.mem[idx] !== exp) begin
                $display("FAIL: mem[%0d] = 0x%08X, exp 0x%08X", idx, u_cpu_top.u_dmem.mem[idx], exp);
                err_cnt = err_cnt + 1;
            end else begin
                $display("PASS: mem[%0d] = 0x%08X", idx, u_cpu_top.u_dmem.mem[idx]);
            end
        end
    endtask

    initial begin
        $dumpfile("tb_cpu_w4_full.vcd");
        $dumpvars(0, tb_cpu_w4_full);

        err_cnt = 0;
        rst_n   = 1'b0;

        #1;
        $readmemh("prog/w4_full.hex", u_cpu_top.u_imem.mem, 0, 29);
        $display("已加载 prog/w4_full.hex");

        #99;
        @(negedge clk);
        rst_n = 1'b1;
        $display("---- 开始执行全指令回归程序 ----");

        // 30 条指令，含跳转跳过若干条，跑 45 拍足够
        repeat (45) @(negedge clk);

        // ---- 运算结果 ----
        check_reg(5'd1,  32'd3);
        check_reg(5'd2,  32'd15);
        check_reg(5'd3,  32'd3);
        check_reg(5'd4,  32'd15);
        check_reg(5'd5,  32'd12);
        check_reg(5'd6,  32'd18);

        // ---- lw 读回 ----
        check_reg(5'd7,  32'd3);
        check_reg(5'd8,  32'd18);

        // ---- 分支：beq 不跳 / bne 跳 / beq 跳 ----
        check_reg(5'd9,  32'd1);
        check_reg(5'd10, 32'd10);

        // ---- jal：链接地址 = pc+4 ----
        check_reg(5'd11, 32'h0000_0054);

        // ---- 被跳过的指令不能生效 ----
        check_reg(5'd12, 32'd0);
        check_reg(5'd13, 32'd13);
        check_reg(5'd14, 32'd0);
        check_reg(5'd0,  32'd0);

        // ---- 内存 ----
        check_mem(6'd0, 32'd3);
        check_mem(6'd1, 32'd15);
        check_mem(6'd2, 32'd12);
        check_mem(6'd3, 32'd18);
        check_mem(6'd4, 32'd0);
        check_mem(6'd5, 32'd13);
        check_mem(6'd6, 32'h0000_0054);

        if (err_cnt == 0)
            $display("=== tb_cpu_w4_full PASS: 0 error ===");
        else
            $display("=== tb_cpu_w4_full FAIL: %0d error ===", err_cnt);

        $finish;
    end

    always @(negedge clk) begin
        if (rst_n) begin
            $display("t=%0t  pc=0x%08X instr=0x%08X alu_y=0x%08X mem_we=%b mem_addr=0x%08X mem_wdata=0x%08X",
                     $time, pc, instr, alu_y, mem_we, mem_addr, mem_wdata);
        end
    end

endmodule
