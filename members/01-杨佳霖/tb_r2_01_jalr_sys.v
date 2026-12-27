//==========================================================
// 文件名  : tb_r2_01_jalr_sys.v
// 模块名  : tb_r2_01_jalr_sys
// 功能    : 第二轮自检整机 testbench（直接例化 cpu_top）
//           覆盖 jalr 目标奇数清零 / 返回地址写回 PC+4 / rd=x0 不写回
//           以及 ecall/ebreak 停机冻结、fence 按 nop 顺序执行
// 作者    : 杨佳霖（01）
// 日期    : 2026-12-21
// 底座    : v2.1（完整 RV32IM，cpu_top 对外观测端口与 v1.0/v2.0 兼容）
// 说明    : 程序机器码在 tb 内直接写入 u_imem.mem[]（与 r2_01_jalr_sys.hex
//           逐字一致），不再使用含中文路径的 $readmemh，避免 Windows 下
//           Icarus/Vivado 静默读空成 nop；判据见 r2_01_jalr_sys.s 头注释。
//==========================================================
`timescale 1ns / 1ps

module tb_r2_01_jalr_sys;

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

    // 通用检查：got 与 exp 严格相等（!== 避免 x 态假通过）
    task check;
        input [383:0] name;
        input [31:0]  got;
        input [31:0]  exp;
        begin
            if (got !== exp) begin
                err_cnt = err_cnt + 1;
                $display("FAIL: %0s = 0x%08X, exp 0x%08X", name, got, exp);
            end else begin
                $display("PASS: %0s = 0x%08X", name, got);
            end
        end
    endtask

    initial begin
        $dumpfile("tb_r2_01_jalr_sys.vcd");
        $dumpvars(0, tb_r2_01_jalr_sys);

        err_cnt = 0;
        rst_n   = 1'b0;

        // 等所有 #0 initial 跑完再灌程序
        // 直接在 tb 内写 imem，避开 Windows 下含中文路径 $readmemh 静默读空的问题
        #1;
        u_cpu_top.u_imem.mem[0]  = 32'h01100093; // 0x00 addi x1, x0, 17
        u_cpu_top.u_imem.mem[1]  = 32'h00408167; // 0x04 jalr x2, x1, 4
        u_cpu_top.u_imem.mem[2]  = 32'h0aa00193; // 0x08 addi x3, x0, 0xaa（被跳过）
        u_cpu_top.u_imem.mem[3]  = 32'h0bb00193; // 0x0C addi x3, x0, 0xbb（被跳过）
        u_cpu_top.u_imem.mem[4]  = 32'h0cc00193; // 0x10 addi x3, x0, 0xcc（被跳过）
        u_cpu_top.u_imem.mem[5]  = 32'h00500213; // 0x14 addi x4, x0, 5（jalr 落点）
        u_cpu_top.u_imem.mem[6]  = 32'h0000100f; // 0x18 fence.i（nop 顺序执行）
        u_cpu_top.u_imem.mem[7]  = 32'h02400067; // 0x1C jalr x0, x0, 0x24
        u_cpu_top.u_imem.mem[8]  = 32'h0dd00293; // 0x20 addi x5, x0, 0xdd（被跳过）
        u_cpu_top.u_imem.mem[9]  = 32'h00100073; // 0x24 ebreak
        u_cpu_top.u_imem.mem[10] = 32'h0ee00313; // 0x28 addi x6, x0, 0xee（不执行）
        $display("imem loaded by tb-encoded 11 instructions (0x00..0x28)");

        #99;
        @(negedge clk);
        rst_n = 1'b1;
        $display("---- start jalr/sys program ----");

        // 第 1 拍：addi x1,x0,17
        @(negedge clk);
        check("R2_x1_eq_17", u_cpu_top.u_regfile.regs[1], 32'd17);

        // 第 2 拍：jalr x2,x1,4 -> 目标 (17+4)&~1 = 0x14；x2 = PC+4 = 0x08
        @(negedge clk);
        check("R2_jalr_target_pc", pc, 32'h14);
        check("R2_jalr_target_lsb0", {31'd0, pc[0]}, 32'd0);
        check("R2_x2_link_PCplus4", u_cpu_top.u_regfile.regs[2], 32'h08);

        // 第 3 拍：addi x4,x0,5（jalr 落点）；x3 应保持 0（被跳过）
        @(negedge clk);
        check("R2_x4_jalr_landing", u_cpu_top.u_regfile.regs[4], 32'd5);
        check("R2_x3_skipped", u_cpu_top.u_regfile.regs[3], 32'd0);

        // 第 4 拍：fence.i 按 nop 顺序执行，halt 保持 0，pc -> 0x1c
        @(negedge clk);
        check("R2_fence_pc_advance", pc, 32'h1c);
        check("R2_fence_no_halt", {31'd0, u_cpu_top.halt}, 32'd0);

        // 第 5 拍：jalr x0,x0,0x24 -> 跳 0x24；rd=x0 不写回（x0 恒 0）
        @(negedge clk);
        check("R2_jalr_x0_pc", pc, 32'h24);
        check("R2_x0_no_write", u_cpu_top.u_regfile.regs[0], 32'd0);
        check("R2_x5_skipped", u_cpu_top.u_regfile.regs[5], 32'd0);

        // 第 6 拍：ebreak -> halt=1，pc 冻结在 0x24，x6 不应执行
        @(negedge clk);
        check("R2_ebreak_halt1", {31'd0, u_cpu_top.halt}, 32'd1);
        check("R2_ebreak_pc_frozen", pc, 32'h24);
        check("R2_x6_not_executed", u_cpu_top.u_regfile.regs[6], 32'd0);

        // 再等 3 拍，验证 halt 持续冻结 PC
        repeat (3) @(negedge clk);
        check("R2_halt_keeps_pc_frozen", pc, 32'h24);
        check("R2_halt_x6_still_zero", u_cpu_top.u_regfile.regs[6], 32'd0);

        $display("--------------------------------------------------");
        if (err_cnt == 0)
            $display("=== tb_r2_01_jalr_sys PASS: 0 error ===");
        else
            $display("=== tb_r2_01_jalr_sys FAIL: %0d error ===", err_cnt);

        $finish;
    end

    // 逐拍日志：negedge 时组合逻辑已稳定
    always @(negedge clk) begin
        if (rst_n) begin
            $display("t=%0t  pc=0x%08X instr=0x%08X alu_y=0x%08X halt=%b",
                     $time, pc, instr, alu_y, u_cpu_top.halt);
        end
    end

endmodule
