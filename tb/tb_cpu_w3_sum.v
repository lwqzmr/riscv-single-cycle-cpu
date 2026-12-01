//==========================================================
// 文件名  : tb_cpu_w3_sum.v
// 模块名  : tb_cpu_w3_sum
// 功能    : 第 3 周验收：1 + 2 + ... + 10 = 55，验证 bne 循环回跳
// 作者    : 员工四（独立全流程）
// 日期    : 2026-12-01
// 判据    : x1 = 55, dmem[0] = 55, pc 至少两次经过 0x0C（循环体）
//==========================================================
`timescale 1ns / 1ps

module tb_cpu_w3_sum;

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
    integer loop_visits;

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

    // 数一数 pc 落在循环入口 0x0C 的次数：正常应为 10 次
    always @(posedge clk) begin
        if (rst_n && (pc == 32'h0000_000C)) begin
            loop_visits = loop_visits + 1;
        end
    end

    initial begin
        $dumpfile("tb_cpu_w3_sum.vcd");
        $dumpvars(0, tb_cpu_w3_sum);

        err_cnt     = 0;
        loop_visits = 0;
        rst_n       = 1'b0;

        #1;
        $readmemh("prog/w3_sum.hex", u_cpu_top.u_imem.mem, 0, 7);
        $display("已加载 prog/w3_sum.hex");

        #99;
        if (pc !== 32'd0) begin
            $display("FAIL: 复位期间 pc = 0x%08X, exp 0", pc);
            err_cnt = err_cnt + 1;
        end

        @(negedge clk);
        rst_n = 1'b1;
        $display("---- 开始执行 W3 求和程序 ----");

        // 3 条准备 + 10 轮 x 3 条 + 2 条收尾 = 35 拍，跑 45 拍留余量
        repeat (45) @(negedge clk);

        $display("循环入口 0x0C 命中 %0d 次（期望 10）", loop_visits);
        if (loop_visits !== 10) begin
            $display("FAIL: 循环次数不对");
            err_cnt = err_cnt + 1;
        end

        check_reg(5'd1, 32'd55);
        check_mem(6'd0, 32'd55);

        if (err_cnt == 0)
            $display("=== tb_cpu_w3_sum PASS: 0 error ===");
        else
            $display("=== tb_cpu_w3_sum FAIL: %0d error ===", err_cnt);

        $finish;
    end

    always @(negedge clk) begin
        if (rst_n) begin
            $display("t=%0t  pc=0x%08X instr=0x%08X x1=%0d x2=%0d mem_we=%b",
                     $time, pc, instr, u_cpu_top.u_regfile.regs[1],
                     u_cpu_top.u_regfile.regs[2], mem_we);
        end
    end

endmodule
