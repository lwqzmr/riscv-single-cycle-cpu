//==========================================================
// 文件名  : tb_r2_12_bltu_bgeu.v
// 模块名  : tb_r2_12_bltu_bgeu
// 功能    : 第二轮认领指令 bltu / bgeu（无符号分支）整机自检
// 作者    : 梁铭皓（12 号）
// 日期    : 2026-12-22
// 底座    : v2.0 完整 RV32IM（rtl/ 目录，cpu_top 对外端口与 v1 兼容）
//
// 覆盖的两个必测边界（任务书 §三）：
//   边界1  0xFFFFFFFF vs 0x00000001：
//          有符号看是 -1 < 1，但无符号 0xFFFFFFFF > 1
//          -> bltu 不跳（落到顺序标记 x5=11）
//          -> bgeu 必须跳（哨兵 x6=0、落点 x7=33）
//   边界2  两数相等（5 vs 5）：
//          -> bltu 不跳（顺序标记 x8=44）
//          -> bgeu 必须跳（哨兵 x9=0、落点 x10=55）
//   被跳过的指令统一写 addi xN,x0,99；若误执行，终态 xN=99 立刻可见。
//
// 判据    : === tb_r2_12_bltu_bgeu PASS: 0 error ===
// 运行    : iverilog -g2001 -o out.vvp rtl/*.v members/12-梁铭皓/tb_r2_12_bltu_bgeu.v
//           vvp out.vvp
//==========================================================
`timescale 1ns / 1ps

module tb_r2_12_bltu_bgeu;

    reg         clk;
    reg         rst_n;

    wire [31:0] pc;
    wire [31:0] instr;
    wire [31:0] alu_y;
    wire        mem_we;
    wire [31:0] mem_addr;
    wire [31:0] mem_wdata;
    wire [31:0] mem_rdata;

    integer err_cnt;

    // 与其余 tb 一致：hex 统一放 prog/ 下（$readmemh 不支持中文路径）
    localparam HEX = "prog/r2_12_bltu_bgeu.hex";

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
        reg [31:0] got;
        begin
            got = u_cpu_top.u_regfile.regs[idx];
            if (got !== exp) begin
                $display("FAIL: x%0d = 0x%08X, exp 0x%08X", idx, got, exp);
                err_cnt = err_cnt + 1;
            end else begin
                $display("PASS: x%0d = 0x%08X", idx, got);
            end
        end
    endtask

    // 记录 pc 是否经过某个地址：用于确认跳转落点/未误入哨兵
    integer visit_0x0C, visit_0x14, visit_0x18, visit_0x28, visit_0x30, visit_0x34;
    always @(posedge clk) begin
        if (rst_n) begin
            if (pc == 32'h0000_000C) visit_0x0C = visit_0x0C + 1;
            if (pc == 32'h0000_0014) visit_0x14 = visit_0x14 + 1;
            if (pc == 32'h0000_0018) visit_0x18 = visit_0x18 + 1;
            if (pc == 32'h0000_0028) visit_0x28 = visit_0x28 + 1;
            if (pc == 32'h0000_0030) visit_0x30 = visit_0x30 + 1;
            if (pc == 32'h0000_0034) visit_0x34 = visit_0x34 + 1;
        end
    end

    initial begin
        $dumpfile("tb_r2_12_bltu_bgeu.vcd");
        $dumpvars(0, tb_r2_12_bltu_bgeu);

        err_cnt     = 0;
        visit_0x0C  = 0; visit_0x14 = 0; visit_0x18 = 0;
        visit_0x28  = 0; visit_0x30 = 0; visit_0x34 = 0;
        rst_n       = 1'b0;

        #1;
        $readmemh(HEX, u_cpu_top.u_imem.mem, 0, 14);
        $display("已加载 %s（15 条指令）", HEX);

        #99;
        if (pc !== 32'd0) begin
            $display("FAIL: 复位期间 pc = 0x%08X, exp 0", pc);
            err_cnt = err_cnt + 1;
        end

        @(negedge clk);
        rst_n = 1'b1;
        $display("---- 开始执行 bltu/bgeu 边界测试 ----");

        // 13 拍执行到 ebreak，跑 22 拍留余量
        repeat (22) @(negedge clk);

        $display("---- 路径观测 ----");
        $display("顺序标记 0x0C 命中 %0d 次（期望 1，bltu 不跳的证据）", visit_0x0C);
        $display("哨兵地址 0x14 命中 %0d 次（期望 0，bgeu 跳过的证据）", visit_0x14);
        $display("落点地址 0x18 命中 %0d 次（期望 1，bgeu 跳对的证据）", visit_0x18);
        $display("顺序标记 0x28 命中 %0d 次（期望 1，相等 bltu 不跳）", visit_0x28);
        $display("哨兵地址 0x30 命中 %0d 次（期望 0，相等 bgeu 跳过）", visit_0x30);
        $display("落点地址 0x34 命中 %0d 次（期望 1，相等 bgeu 跳对）", visit_0x34);

        if (visit_0x0C !== 1 || visit_0x14 !== 0 || visit_0x18 !== 1 ||
            visit_0x28 !== 1 || visit_0x30 !== 0 || visit_0x34 !== 1) begin
            $display("FAIL: PC 路径不符预期");
            err_cnt = err_cnt + 1;
        end

        $display("---- 终态检查 ----");
        check_reg(5'd1,  32'hFFFF_FFFF);   // 有符号 -1
        check_reg(5'd2,  32'h0000_0001);   // 1
        check_reg(5'd3,  32'd5);           // 相等用例左值
        check_reg(5'd4,  32'd5);           // 相等用例右值
        check_reg(5'd5,  32'd11);          // 边界1 bltu 不跳的顺序标记
        check_reg(5'd6,  32'd0);           // 边界1 bgeu 哨兵（99 则失败）
        check_reg(5'd7,  32'd33);          // 边界1 bgeu 落点
        check_reg(5'd8,  32'd44);          // 边界2 bltu 不跳的顺序标记
        check_reg(5'd9,  32'd0);           // 边界2 bgeu 哨兵（99 则失败）
        check_reg(5'd10, 32'd55);          // 边界2 bgeu 落点

        if (err_cnt == 0)
            $display("=== tb_r2_12_bltu_bgeu PASS: 0 error ===");
        else
            $display("=== tb_r2_12_bltu_bgeu FAIL: %0d error ===", err_cnt);

        $finish;
    end

    // 逐拍波形打印
    always @(negedge clk) begin
        if (rst_n) begin
            $display("t=%0t pc=0x%08X instr=0x%08X alu_y=0x%08X x1=0x%08X x5=%0d x6=%0d x7=%0d",
                     $time, pc, instr, alu_y,
                     u_cpu_top.u_regfile.regs[1],
                     u_cpu_top.u_regfile.regs[5],
                     u_cpu_top.u_regfile.regs[6],
                     u_cpu_top.u_regfile.regs[7]);
        end
    end

endmodule
