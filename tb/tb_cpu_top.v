//==========================================================
// 文件名  : tb_cpu_top.v
// 模块名  : tb_cpu_top
// 功能    : 空壳阶段的冒烟测试（只验 4 件事）
//   1) 能编译、能 elaborate
//   2) 复位有效：rst_n 拉低后 pc == 0
//   3) 时钟跑 20 拍不崩
//   4) clk / rst_n / pc 上不出现 X
//
// 预期现象：pc 一直是 0，存储与寄存器全是 0。
// **这是对的**，因为 8 个子模块此刻都是空壳。别为了让波形好看往壳里加逻辑。
//
// 注意：pc.v 的 owner 填入真实逻辑后，本 tb 里「pc 恒 0」的期望就失效了，
// 要改成「每个 posedge 加 4」。那是阶段变化导致的正常修改，
// 与「为了让仿真变绿而改期望值」是两回事。
//==========================================================
`timescale 1ns / 1ps

module tb_cpu_top;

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
    integer i;

    // ---------------- 待测顶层 ----------------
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

    // ---------------- 时钟：10 ns 周期（100 MHz） ----------------
    initial clk = 1'b0;
    always #5 clk = ~clk;

    // ---------------- 激励与检查 ----------------
    initial begin
        err_cnt = 0;

        // 上电即复位
        rst_n = 1'b0;
        #100;

        // 检查 1：复位期间 pc 必须是 0
        if (pc !== 32'd0) begin
            $display("FAIL: 复位期间 pc = 0x%08X，期望 0x00000000", pc);
            err_cnt = err_cnt + 1;
        end else begin
            $display("PASS: 复位期间 pc = 0");
        end

        // 检查 2：clk / rst_n / pc 上无 X
        if (((^clk) === 1'bx) || ((^rst_n) === 1'bx) || ((^pc) === 1'bx)) begin
            $display("FAIL: clk/rst_n/pc 有 X   clk=%b rst_n=%b pc=0x%08X", clk, rst_n, pc);
            err_cnt = err_cnt + 1;
        end else begin
            $display("PASS: clk / rst_n / pc 无 X");
        end

        // 释放复位
        @(negedge clk);
        rst_n = 1'b1;
        $display("---- rst_n 已释放，开始跑 20 拍 ----");

        // 检查 3 / 4：跑 20 拍不崩、不打 X
        for (i = 0; i < 20; i = i + 1) begin
            @(posedge clk);
            #1;
            if ((^pc) === 1'bx) begin
                $display("FAIL: 第 %0d 拍 pc 出现 X", i);
                err_cnt = err_cnt + 1;
            end
            if (pc !== 32'd0) begin
                $display("FAIL: 第 %0d 拍 pc = 0x%08X，空壳阶段期望恒 0", i, pc);
                err_cnt = err_cnt + 1;
            end
        end

        $display("---- 20 拍结束 ----");
        $display("观察值: pc=0x%08X instr=0x%08X alu_y=0x%08X mem_we=%b mem_addr=0x%08X mem_rdata=0x%08X",
                 pc, instr, alu_y, mem_we, mem_addr, mem_rdata);

        if (err_cnt == 0)
            $display("=== tb_cpu_top SMOKE PASS: 0 error ===");
        else
            $display("=== tb_cpu_top SMOKE FAIL: %0d error ===", err_cnt);

        $finish;
    end

endmodule
