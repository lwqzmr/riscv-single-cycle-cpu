//==========================================================
// 文件名  : tb_r3_07_branch_flush.v
// 模块名  : tb_r3_07_branch_flush
// 功能    : 第三轮 07 全森澧 —— 5 级流水线分支/跳转控制冒险与 2 拍冲刷专项验证
// 作者    : 全森澧（07）
// 日期    : 2026-12-27
// 底座    : pipeline/rtl (cpu_pipe_top, 5 级 RV32IM) + rtl/ 9 个功能子模块（零改动）
//
// 测什么：
//   1) beq/bne/blt/bge 命中与落空：命中拍 flush_flag 恰好 1 拍，IF/ID 与 ID/EX
//      各冲掉 1 条投机指令（即紧随分支的 2 条顺序指令），随后 EX 级 2 拍气泡，
//      flush 后的那一拍 pc 跳到目标
//   2) jal / jalr：同样 1 拍 flush + 2 拍气泡；链接写回正确（x7=0xA8、x11=0xBC）
//   3) 被冲刷的投机指令无副作用：6 条 sw 不写内存、7 条 addi 不写寄存器、
//      1 条 ebreak 不触发停机
//   4) 4 个不命中的分支（beq/bne/blt/bge 各 1）不产生 flush，顺序落入的指令正常执行
//
// 运行（仓库根目录）：
//   iverilog -g2001 -Wall -o out.vvp rtl/pc.v rtl/imem.v rtl/decoder.v rtl/imm_gen.v \
//     rtl/regfile.v rtl/alu.v rtl/branch_unit.v rtl/dmem.v rtl/mul_unit.v \
//     pipeline/rtl/*.v members/07-全森澧/tb_r3_07_branch_flush.v
//   vvp out.vvp
// 期望：=== tb_r3_07_branch_flush PASS: 0 error ===
//==========================================================
`timescale 1ns / 1ps

module tb_r3_07_branch_flush;

    reg         clk, rst_n;
    wire [31:0] pc, instr, alu_y, mem_addr, mem_wdata, mem_rdata, halt_pc;
    wire        mem_we, halted, stall_flag, flush_flag;

    integer     errors, cyc, idx;
    integer     flush_n, flush_rise_n, stall_n;
    integer     pending;              // 冲掉之后还欠几个气泡
    integer     i;
    reg         prev_fl;
    reg         chk_pc;
    reg  [31:0] want_pc;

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

    // EX 级气泡判据：
    //   第 1 拍气泡 = ID/EX flush 后的全零寄存器（ex_pc=0 且无控制有效）
    //   第 2 拍气泡 = IF/ID flush 出的 NOP(0x00000013: addi x0,x0,0) 进 EX，
    //                 rd=0 被 regfile 丢弃，效果等同气泡（所以允许 reg_we=1 && rd=0）
    wire ex_bubble = (u_cpu.ex_pc == 32'd0) &&
                     (!u_cpu.ex_reg_we || (u_cpu.ex_rd == 5'd0)) &&
                     !u_cpu.ex_mem_we && !u_cpu.ex_halt &&
                     (u_cpu.ex_branch_op == 3'b000) && (u_cpu.ex_jump == 2'b00);

    task fail;
        input [255:0] msg;
        begin
            $display("FAIL: %0s", msg);
            errors = errors + 1;
        end
    endtask

    task chk_reg;
        input [4:0]   r;
        input [31:0]  exp;
        input [127:0] tag;
        begin
            if (u_cpu.u_regfile.regs[r] !== exp) begin
                $display("FAIL [%0s]: x%0d=0x%08h exp=0x%08h", tag, r, u_cpu.u_regfile.regs[r], exp);
                errors = errors + 1;
            end
        end
    endtask

    task chk_mem;
        input integer w;
        input [31:0]  exp;
        input [127:0] tag;
        begin
            if (u_cpu.u_dmem.mem[w] !== exp) begin
                $display("FAIL [%0s]: dmem[%0d]=0x%08h exp=0x%08h", tag, w, u_cpu.u_dmem.mem[w], exp);
                errors = errors + 1;
            end
        end
    endtask

    initial begin
        errors = 0; idx = 0;
        flush_n = 0; flush_rise_n = 0; stall_n = 0;
        pending = 0; prev_fl = 0; chk_pc = 0; want_pc = 32'd0;

        //================= 测试程序（57 条，0x00~0xE0）=================
        // 前置：x1=5, x2=5, x3=10, x4=3, x5=-1
        u_cpu.u_imem.mem[ 0] = 32'h00500093; // 0x00: addi x1, x0, 5
        u_cpu.u_imem.mem[ 1] = 32'h00500113; // 0x04: addi x2, x0, 5
        u_cpu.u_imem.mem[ 2] = 32'h00A00193; // 0x08: addi x3, x0, 10
        u_cpu.u_imem.mem[ 3] = 32'h00300213; // 0x0C: addi x4, x0, 3
        u_cpu.u_imem.mem[ 4] = 32'hFFF00293; // 0x10: addi x5, x0, -1
        // S1: beq 命中（x1==x2）→ 冲掉 0x18 的 sw 与 0x1C 的 addi
        u_cpu.u_imem.mem[ 5] = 32'h00208663; // 0x14: beq  x1, x2, +12 -> 0x20
        u_cpu.u_imem.mem[ 6] = 32'h10102023; // 0x18: sw   x1, 0x100(x0)   [投机, 必须冲掉]
        u_cpu.u_imem.mem[ 7] = 32'h30900A13; // 0x1C: addi x20, x0, 777    [投机, 必须冲掉]
        u_cpu.u_imem.mem[ 8] = 32'h00130313; // 0x20: addi x6, x6, 1       (S1 目标, x6=1)
        // S2: beq 落空（5!=10）→ 不冲刷，0x28/0x2C 正常执行
        u_cpu.u_imem.mem[ 9] = 32'h00308663; // 0x24: beq  x1, x3, +12 -> 0x30 (不跳)
        u_cpu.u_imem.mem[10] = 32'h00700A93; // 0x28: addi x21, x0, 7
        u_cpu.u_imem.mem[11] = 32'h00800B13; // 0x2C: addi x22, x0, 8
        u_cpu.u_imem.mem[12] = 32'h00130313; // 0x30: addi x6, x6, 1       (x6=2)
        // S3: bne 命中（5!=10）→ 冲掉 0x38 的 sw 与 0x3C 的 addi
        u_cpu.u_imem.mem[13] = 32'h00309663; // 0x34: bne  x1, x3, +12 -> 0x40
        u_cpu.u_imem.mem[14] = 32'h10302223; // 0x38: sw   x3, 0x104(x0)   [投机, 必须冲掉]
        u_cpu.u_imem.mem[15] = 32'h06F00B93; // 0x3C: addi x23, x0, 111    [投机, 必须冲掉]
        u_cpu.u_imem.mem[16] = 32'h00130313; // 0x40: addi x6, x6, 1       (x6=3)
        // S4: bne 落空（x1==x2）
        u_cpu.u_imem.mem[17] = 32'h00209663; // 0x44: bne  x1, x2, +12 -> 0x50 (不跳)
        u_cpu.u_imem.mem[18] = 32'h00900C13; // 0x48: addi x24, x0, 9
        u_cpu.u_imem.mem[19] = 32'h00A00C93; // 0x4C: addi x25, x0, 10
        u_cpu.u_imem.mem[20] = 32'h00130313; // 0x50: addi x6, x6, 1       (x6=4)
        // S5: blt 命中（3<10）→ 冲掉 0x58 的 ebreak 与 0x5C 的 addi
        u_cpu.u_imem.mem[21] = 32'h00324663; // 0x54: blt  x4, x3, +12 -> 0x60
        u_cpu.u_imem.mem[22] = 32'h00100073; // 0x58: ebreak               [投机, 必须冲掉, 不得停机]
        u_cpu.u_imem.mem[23] = 32'h0DE00D13; // 0x5C: addi x26, x0, 222    [投机, 必须冲掉]
        u_cpu.u_imem.mem[24] = 32'h00130313; // 0x60: addi x6, x6, 1       (x6=5)
        // S6: blt 落空（10<3 假）
        u_cpu.u_imem.mem[25] = 32'h0041C663; // 0x64: blt  x3, x4, +12 -> 0x70 (不跳)
        u_cpu.u_imem.mem[26] = 32'h00B00D93; // 0x68: addi x27, x0, 11
        u_cpu.u_imem.mem[27] = 32'h00C00E13; // 0x6C: addi x28, x0, 12
        u_cpu.u_imem.mem[28] = 32'h00130313; // 0x70: addi x6, x6, 1       (x6=6)
        // S6b: blt 有符号命中（-1 < 5）→ 冲掉 0x78 的 sw 与 0x7C 的 addi
        u_cpu.u_imem.mem[29] = 32'h0012C663; // 0x74: blt  x5, x1, +12 -> 0x80
        u_cpu.u_imem.mem[30] = 32'h10102423; // 0x78: sw   x1, 0x108(x0)   [投机, 必须冲掉]
        u_cpu.u_imem.mem[31] = 32'h14D00E93; // 0x7C: addi x29, x0, 333    [投机, 必须冲掉]
        u_cpu.u_imem.mem[32] = 32'h00130313; // 0x80: addi x6, x6, 1       (x6=7)
        // S7: bge 命中（10>=3）→ 冲掉 0x88 的 sw 与 0x8C 的 addi
        u_cpu.u_imem.mem[33] = 32'h0041D663; // 0x84: bge  x3, x4, +12 -> 0x90
        u_cpu.u_imem.mem[34] = 32'h10302623; // 0x88: sw   x3, 0x10C(x0)   [投机, 必须冲掉]
        u_cpu.u_imem.mem[35] = 32'h1BC00F13; // 0x8C: addi x30, x0, 444    [投机, 必须冲掉]
        u_cpu.u_imem.mem[36] = 32'h00130313; // 0x90: addi x6, x6, 1       (x6=8)
        // S8: bge 落空（3>=10 假）
        u_cpu.u_imem.mem[37] = 32'h00325663; // 0x94: bge  x4, x3, +12 -> 0xA0 (不跳)
        u_cpu.u_imem.mem[38] = 32'h00D00F93; // 0x98: addi x31, x0, 13
        u_cpu.u_imem.mem[39] = 32'h00E00413; // 0x9C: addi x8, x0, 14
        u_cpu.u_imem.mem[40] = 32'h00130313; // 0xA0: addi x6, x6, 1       (x6=9)
        // S9: jal x7, +12（目标 0xB0）→ 冲掉 0xA8 的 sw 与 0xAC 的 addi
        u_cpu.u_imem.mem[41] = 32'h00C003EF; // 0xA4: jal  x7, +12 -> 0xB0 ; x7 = 0xA8
        u_cpu.u_imem.mem[42] = 32'h10102823; // 0xA8: sw   x1, 0x110(x0)   [投机, 必须冲掉]
        u_cpu.u_imem.mem[43] = 32'h22B00493; // 0xAC: addi x9, x0, 555     [投机, 必须冲掉]
        u_cpu.u_imem.mem[44] = 32'h00130313; // 0xB0: addi x6, x6, 1       (x6=10)
        // S10: jalr x11, 0(x10)（x10=0xD0）→ 冲掉 0xBC 的 sw 与 0xC0 的 addi
        u_cpu.u_imem.mem[45] = 32'h0D000513; // 0xB4: addi x10, x0, 208 (=0xD0)
        u_cpu.u_imem.mem[46] = 32'h000505E7; // 0xB8: jalr x11, 0(x10) -> 0xD0 ; x11 = 0xBC
        u_cpu.u_imem.mem[47] = 32'h10102A23; // 0xBC: sw   x1, 0x114(x0)   [投机, 必须冲掉]
        u_cpu.u_imem.mem[48] = 32'h29A00693; // 0xC0: addi x13, x0, 666    [投机, 必须冲掉]
        u_cpu.u_imem.mem[49] = 32'h00000013; // 0xC4: nop（空隙）
        u_cpu.u_imem.mem[50] = 32'h00000013; // 0xC8: nop
        u_cpu.u_imem.mem[51] = 32'h00000013; // 0xCC: nop
        u_cpu.u_imem.mem[52] = 32'h00130313; // 0xD0: addi x6, x6, 1       (x6=11)
        // 收尾：正常 store/lw 对照（证明 dmem 通路本身好），然后真停机
        u_cpu.u_imem.mem[53] = 32'h12602023; // 0xD4: sw   x6, 0x120(x0)   (mem[72]=11)
        u_cpu.u_imem.mem[54] = 32'h12002603; // 0xD8: lw   x12, 0x120(x0)
        u_cpu.u_imem.mem[55] = 32'h00100073; // 0xDC: ebreak               (真正停机)
        u_cpu.u_imem.mem[56] = 32'h30900713; // 0xE0: addi x14, x0, 777    (停机后不可执行)

        rst_n = 1'b0;
        #22;
        rst_n = 1'b1;

        //================= 逐拍运行 + 时序断言 =================
        cyc = 0;
        while (cyc < 120 && !halted) begin
            @(posedge clk);
            #1;
            cyc = cyc + 1;

            // 1) 上一拍发生了 flush → 这一拍 pc 必须已经是跳转目标
            if (chk_pc) begin
                if (pc !== want_pc) begin
                    $display("FAIL [pc_jump]: cycle %0d pc=0x%08h expected=0x%08h", cyc, pc, want_pc);
                    errors = errors + 1;
                end
                chk_pc = 1'b0;
            end

            // 2) 本拍冲刷：计数 + 记下目标 + 欠 2 拍气泡
            if (flush_flag) begin
                flush_n = flush_n + 1;
                if (!prev_fl) flush_rise_n = flush_rise_n + 1;
                if (pending != 0) begin
                    $display("FAIL [flush_overlap]: cycle %0d bubble window not finished before next flush", cyc);
                    errors = errors + 1;
                end
                pending = 2;
                want_pc = u_cpu.ex_jump_target;
                chk_pc  = 1'b1;
                $display("  FLUSH @cycle %0d: ex_pc=0x%08h -> target 0x%08h (op=%b jmp=%b)",
                         cyc, u_cpu.ex_pc, u_cpu.ex_jump_target,
                         u_cpu.ex_branch_op, u_cpu.ex_jump);
            end else if (pending > 0) begin
                if (ex_bubble) begin
                    pending = pending - 1;
                end else begin
                    $display("FAIL [bubble]: cycle %0d expect EX bubble, got ex_pc=0x%08h reg_we=%b",
                             cyc, u_cpu.ex_pc, u_cpu.ex_reg_we);
                    errors = errors + 1;
                    pending = 0;
                end
            end

            if (stall_flag) stall_n = stall_n + 1;
            prev_fl = flush_flag;
        end

        $display("finished: cyc=%0d halted=%b halt_pc=0x%08h flushes=%0d (rises=%0d) stalls=%0d",
                 cyc, halted, halt_pc, flush_n, flush_rise_n, stall_n);

        //================= 计数与收尾断言 =================
        if (pending !== 0) fail("pending_bubble: simulation ended before bubbles finished");

        if (flush_n !== 7)      begin $display("FAIL [flush_n]: %0d exp 7", flush_n); errors = errors + 1; end
        if (flush_rise_n !== 7) begin $display("FAIL [flush_rise_n]: %0d exp 7", flush_rise_n); errors = errors + 1; end
        if (stall_n !== 0)      begin $display("FAIL [stall_n]: %0d exp 0 (no Load-Use in this program)", stall_n); errors = errors + 1; end
        if (halted !== 1'b1)    fail("halted != 1");
        if (halt_pc !== 32'h0000_00DC) begin
            $display("FAIL [halt_pc]: 0x%08h exp 0x000000DC (speculative ebreak@0x58 must not take effect)", halt_pc);
            errors = errors + 1;
        end

        //================= 寄存器终值：不命中的落入执行、命中的目标执行 =================
        chk_reg(5'd1,  32'h0000_0005, "x1_init");
        chk_reg(5'd2,  32'h0000_0005, "x2_init");
        chk_reg(5'd3,  32'h0000_000A, "x3_init");
        chk_reg(5'd4,  32'h0000_0003, "x4_init");
        chk_reg(5'd5,  32'hFFFF_FFFF, "x5_neg1");
        // 11 个目标标记都执行过
        chk_reg(5'd6,  32'd11,        "x6_11_targets");
        // 跳转链接
        chk_reg(5'd7,  32'h0000_00A8, "jal_link");
        chk_reg(5'd11, 32'h0000_00BC, "jalr_link");
        chk_reg(5'd10, 32'd208,       "jalr_base_0xD0");
        // 4 个落空分支必须顺序执行落入的 2 条指令
        chk_reg(5'd21, 32'd7,         "S2_beq_not_taken_x21");
        chk_reg(5'd22, 32'd8,         "S2_beq_not_taken_x22");
        chk_reg(5'd24, 32'd9,         "S4_bne_not_taken_x24");
        chk_reg(5'd25, 32'd10,        "S4_bne_not_taken_x25");
        chk_reg(5'd27, 32'd11,        "S6_blt_not_taken_x27");
        chk_reg(5'd28, 32'd12,        "S6_blt_not_taken_x28");
        chk_reg(5'd31, 32'd13,        "S8_bge_not_taken_x31");
        chk_reg(5'd8,  32'd14,        "S8_bge_not_taken_x8");
        // 被冲刷的 7 条投机 addi 必须一个都没写进寄存器
        chk_reg(5'd20, 32'd0,         "squash_addi_x20");
        chk_reg(5'd23, 32'd0,         "squash_addi_x23");
        chk_reg(5'd26, 32'd0,         "squash_addi_x26");
        chk_reg(5'd29, 32'd0,         "squash_addi_x29");
        chk_reg(5'd30, 32'd0,         "squash_addi_x30");
        chk_reg(5'd9,  32'd0,         "squash_addi_x9");
        chk_reg(5'd13, 32'd0,         "squash_addi_x13");
        // 停机后 0xE0 不可执行
        chk_reg(5'd14, 32'd0,         "after_ebreak_not_executed");
        // 收尾 lw 读回
        chk_reg(5'd12, 32'd11,        "sw_lw_control_x12");

        //================= 内存：6 条投机 sw 均未落盘 =================
        for (i = 0; i < 6; i = i + 1)
            chk_mem(64 + i, 32'd0, "squash_sw_dmem");

        chk_mem(72, 32'd11, "sw_lw_control_dmem[72]");

        if (errors == 0)
            $display("=== tb_r3_07_branch_flush PASS: 0 error ===");
        else
            $display("=== tb_r3_07_branch_flush FAIL: %0d error ===", errors);
        $finish;
    end

endmodule
