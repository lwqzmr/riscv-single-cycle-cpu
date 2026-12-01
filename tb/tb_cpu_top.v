//==========================================================
// 文件名  : tb_cpu_top.v
// 模块名  : tb_cpu_top
// 功能    : 顶层集成测试（第 2 周验收）：跑 addi / addi / add / sw
// 作者    : 员工四（独立全流程）
// 日期    : 2026-12-01
//
// 阶段说明（重要）：
//   骨架阶段本 tb 期望「pc 恒 0」；pc.v 填入真实逻辑后该期望自然失效，
//   按文件头原注升级为「每个 posedge 加 4」。这不是为了让仿真变绿改期望，
//   而是阶段从「空壳」进入「真跑程序」后的正常修改。
//
// 判据：x1=5, x2=3, x3=8, dmem[0]=8, pc 顺序推进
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
    reg [31:0] prev_pc;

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
        $dumpfile("tb_cpu_top.vcd");
        $dumpvars(0, tb_cpu_top);

        err_cnt = 0;
        rst_n   = 1'b0;

        // 等所有 #0 initial 跑完再灌程序
        #1;
        $readmemh("prog/w2_add_sw.hex", u_cpu_top.u_imem.mem, 0, 4);
        $display("已加载 prog/w2_add_sw.hex");

        #99;
        // 检查 1：复位期间 pc = 0
        if (pc !== 32'd0) begin
            $display("FAIL: 复位期间 pc = 0x%08X, exp 0", pc);
            err_cnt = err_cnt + 1;
        end else begin
            $display("PASS: 复位期间 pc = 0");
        end

        // 检查 2：clk / rst_n / pc 无 X
        if (((^clk) === 1'bx) || ((^rst_n) === 1'bx) || ((^pc) === 1'bx)) begin
            $display("FAIL: clk/rst_n/pc 有 X   clk=%b rst_n=%b pc=0x%08X", clk, rst_n, pc);
            err_cnt = err_cnt + 1;
        end else begin
            $display("PASS: clk / rst_n / pc 无 X");
        end

        @(negedge clk);
        rst_n = 1'b1;
        $display("---- rst_n 已释放，开始执行 W2 程序 ----");

        // 检查 3：前 8 拍 pc 每拍 +4（W2 没有分支）
        prev_pc = pc;
        for (i = 0; i < 8; i = i + 1) begin
            @(negedge clk);
            if (i > 0 && pc !== prev_pc + 32'd4) begin
                $display("FAIL: 第 %0d 拍 pc=0x%08X，上一拍 0x%08X，期望 +4", i, pc, prev_pc);
                err_cnt = err_cnt + 1;
            end
            prev_pc = pc;
        end
        $display("PASS: pc 前 8 拍顺序 +4，末值 = 0x%08X", pc);

        // 检查 4：程序结果
        check_reg(5'd1, 32'd5);
        check_reg(5'd2, 32'd3);
        check_reg(5'd3, 32'd8);
        check_mem(6'd0, 32'd8);
        check_reg(5'd0, 32'd0);         // x0 双保护

        if (err_cnt == 0)
            $display("=== tb_cpu_top PASS: 0 error ===");
        else
            $display("=== tb_cpu_top FAIL: %0d error ===", err_cnt);

        $finish;
    end

    // 逐拍日志：在 negedge 打印，此时组合逻辑已稳定
    always @(negedge clk) begin
        if (rst_n) begin
            $display("t=%0t  pc=0x%08X instr=0x%08X alu_y=0x%08X mem_we=%b mem_addr=0x%08X mem_wdata=0x%08X mem_rdata=0x%08X",
                     $time, pc, instr, alu_y, mem_we, mem_addr, mem_wdata, mem_rdata);
        end
    end

endmodule
