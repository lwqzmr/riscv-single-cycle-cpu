//==========================================================
// 文件名  : tb_r2_07_blt_bge.v
// 模块名  : tb_r2_07_blt_bge
// 功能    : 第二轮自检 07 全森澧 —— 整机验证 blt / bge（有符号 < / >= 分支）
// 作者    : 全森澧（07）
// 日期    : 2026-12-21
// 底座    : v2.0 完整 RV32I（40 条），直接例化 cpu_top
//
// 测什么（任务书两个必测边界 + 补充）：
//   E1  -1 vs +1      : blt 命中跳（跳过下一条），bge 不跳（顺序执行）
//   E2  两数相等      : blt 不跳（落空），bge 必须跳（跳过下一条）
//   E3  被跳过指令无副作用：寄存器写不生效；跳过的 sw 不写内存；且探针确认
//                        这些 pc 从未被执行到
//   E4  INT_MIN vs INT_MAX：有符号比较极值边界（blt 命中、bge 命中）
//   E5  后向分支（负偏移）：bge 循环 4 次命中 + 1 次落空，1..5 求和 = 15
//   E6  decoder 控制信号逐项核对 + 分支目标 alu_y = pc + imm 实测
//
// 运行：iverilog -g2001 -o out.vvp rtl/*.v members/07-全森澧/tb_r2_07_blt_bge.v && vvp out.vvp
// 期望：=== tb_r2_07_blt_bge PASS: 0 error ===
//==========================================================
`timescale 1ns / 1ps

module tb_r2_07_blt_bge;

    reg         clk, rst_n;
    wire [31:0] pc, instr, alu_y, mem_addr, mem_wdata, mem_rdata;
    wire        mem_we;
    integer     errors;
    integer     idx;

    // 探针计数（确认关键拍真的走到，且被跳过的 pc 从未执行）
    integer     probe_blt;          // pc=0x08  blt x1,x2,+8  命中跳
    integer     probe_bge_nt;       // pc=0x10  bge x1,x2,+8  落空
    integer     probe_blt_eq_nt;    // pc=0x18  blt x1,x1,+8  相等落空
    integer     probe_bge_eq;       // pc=0x20  bge x1,x1,+8  相等命中跳
    integer     probe_loop;         // pc=0x7C  bge x16,x17,-8 循环（多次）
    integer     probe_loop_taken;
    integer     probe_loop_not;
    integer     probe_skipped;      // 被跳过的 pc 被执行到的次数（必须为 0）

    cpu_top u_cpu (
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

    // ---------------- 指令编码函数 ----------------
    function [31:0] enc_i;
        input [11:0] imm; input [4:0] rs1; input [2:0] f3; input [4:0] rd; input [6:0] op;
        enc_i = {imm, rs1, f3, rd, op};
    endfunction

    function [31:0] enc_r;
        input [6:0] f7; input [4:0] rs2, rs1; input [2:0] f3; input [4:0] rd;
        enc_r = {f7, rs2, rs1, f3, rd, 7'b0110011};
    endfunction

    function [31:0] enc_s;
        input [11:0] imm; input [4:0] rs2, rs1; input [2:0] f3;
        enc_s = {imm[11:5], rs2, rs1, f3, imm[4:0], 7'b0100011};
    endfunction

    function [31:0] enc_u;
        input [19:0] imm20; input [4:0] rd; input [6:0] op;
        enc_u = {imm20, rd, op};
    endfunction

    // B 型：off 是字节偏移（有符号），低 1 位恒 0
    function [31:0] enc_b;
        input integer off;
        input [4:0] rs1, rs2;
        input [2:0] f3;
        reg [12:0] imm;
        begin
            imm = off[12:0];
            enc_b = {imm[12], imm[10:5], rs2, rs1, f3, imm[4:1], imm[11], 7'b1100011};
        end
    endfunction

    // ---------------- 检查任务 ----------------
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
                $display("FAIL [%0s]: x%0d=0x%08h exp=0x%08h",
                         tag, r, u_cpu.u_regfile.regs[r], exp);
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
                $display("FAIL [%0s]: dmem[%0d]=0x%08h exp=0x%08h",
                         tag, w, u_cpu.u_dmem.mem[w], exp);
                errors = errors + 1;
            end
        end
    endtask

    // ---------------- 控制信号探针 ----------------
    // 上升沿采样"该拍 pc 对应"的组合信号（与指令同拍）
    always @(posedge clk) begin
        if (rst_n) begin

            // ---- 被跳过指令的 pc：一次都不该出现 ----
            if (pc == 32'h0000_000C || pc == 32'h0000_0024 ||
                pc == 32'h0000_003C || pc == 32'h0000_005C ||
                pc == 32'h0000_0064 || pc == 32'h0000_0084)
                probe_skipped = probe_skipped + 1;

            // ---- 拍 A: pc=0x08  blt x1,x2,+8（-1 < +1 → 命中跳）----
            if (pc == 32'h0000_0008) begin
                probe_blt = probe_blt + 1;
                if (instr !== 32'h0020_C463) fail("A.instr != 0x0020C463 (blt x1,x2,+8)");
                if (u_cpu.branch_op !== 3'b011) fail("A.branch_op != BR_BLT(011)");
                if (u_cpu.imm_sel   !== 3'b010) fail("A.imm_sel != IMM_B(010)");
                if (u_cpu.alu_op    !== 4'b0000) fail("A.alu_op != ADD(0000)");
                if (u_cpu.alu_a_sel !== 2'b01)  fail("A.alu_a_sel != A_PC(01)");
                if (u_cpu.alu_b_sel !== 1'b1)   fail("A.alu_b_sel != 1 (取 imm)");
                if (u_cpu.reg_we    !== 1'b0)   fail("A.reg_we != 0");
                if (u_cpu.mem_we    !== 1'b0)   fail("A.mem_we != 0");
                if (u_cpu.wb_sel    !== 2'b00)  fail("A.wb_sel != WB_ALU(00)");
                if (u_cpu.jump      !== 2'b00)  fail("A.jump != JMP_NONE(00)");
                if (u_cpu.mem_op    !== 3'b010) fail("A.mem_op != 010 (default)");
                if (u_cpu.halt      !== 1'b0)   fail("A.halt != 0");
                if (u_cpu.imm       !== 32'h0000_0008) fail("A.imm != 8");
                if (alu_y           !== 32'h0000_0010) fail("A.alu_y != 0x10 (pc+8 分支目标)");
                if (u_cpu.branch_taken !== 1'b1) fail("A.branch_taken != 1");
                if (u_cpu.pc_sel    !== 1'b1)   fail("A.pc_sel != 1");
                if (u_cpu.pc_next   !== 32'h0000_0010) fail("A.pc_next != 0x10");
            end

            // ---- 拍 B: pc=0x10  bge x1,x2,+8（-1 >= +1 → 落空）----
            if (pc == 32'h0000_0010) begin
                probe_bge_nt = probe_bge_nt + 1;
                if (instr !== 32'h0020_D463) fail("B.instr != 0x0020D463 (bge x1,x2,+8)");
                if (u_cpu.branch_op !== 3'b100) fail("B.branch_op != BR_BGE(100)");
                if (u_cpu.imm_sel   !== 3'b010) fail("B.imm_sel != IMM_B(010)");
                if (u_cpu.alu_a_sel !== 2'b01)  fail("B.alu_a_sel != A_PC(01)");
                if (u_cpu.alu_b_sel !== 1'b1)   fail("B.alu_b_sel != 1 (取 imm)");
                if (u_cpu.reg_we    !== 1'b0)   fail("B.reg_we != 0");
                if (u_cpu.mem_we    !== 1'b0)   fail("B.mem_we != 0");
                if (u_cpu.jump      !== 2'b00)  fail("B.jump != JMP_NONE(00)");
                if (u_cpu.imm       !== 32'h0000_0008) fail("B.imm != 8");
                if (alu_y           !== 32'h0000_0018) fail("B.alu_y != 0x18 (pc+8 目标，画得出来但不采用)");
                if (u_cpu.branch_taken !== 1'b0) fail("B.branch_taken != 0");
                if (u_cpu.pc_sel    !== 1'b0)   fail("B.pc_sel != 0");
                if (u_cpu.pc_next   !== 32'h0000_0014) fail("B.pc_next != 0x14 (落空走 pc+4)");
            end

            // ---- 拍 C: pc=0x18  blt x1,x1,+8（相等 → 不跳）----
            if (pc == 32'h0000_0018) begin
                probe_blt_eq_nt = probe_blt_eq_nt + 1;
                if (instr !== 32'h0010_C463) fail("C.instr != 0x0010C463 (blt x1,x1,+8)");
                if (u_cpu.branch_op !== 3'b011) fail("C.branch_op != BR_BLT(011)");
                if (u_cpu.branch_taken !== 1'b0) fail("C.branch_taken != 0 (相等时 blt 落空)");
                if (alu_y !== 32'h0000_0020) fail("C.alu_y != 0x20");
                if (u_cpu.pc_next !== 32'h0000_001C) fail("C.pc_next != 0x1C");
            end

            // ---- 拍 D: pc=0x20  bge x1,x1,+8（相等 → 必须跳）----
            if (pc == 32'h0000_0020) begin
                probe_bge_eq = probe_bge_eq + 1;
                if (instr !== 32'h0010_D463) fail("D.instr != 0x0010D463 (bge x1,x1,+8)");
                if (u_cpu.branch_op !== 3'b100) fail("D.branch_op != BR_BGE(100)");
                if (u_cpu.branch_taken !== 1'b1) fail("D.branch_taken != 1 (相等时 bge 必跳)");
                if (alu_y !== 32'h0000_0028) fail("D.alu_y != 0x28");
                if (u_cpu.pc_next !== 32'h0000_0028) fail("D.pc_next != 0x28");
            end

            // ---- 拍 E: pc=0x7C  bge x16,x17,-8（后向分支循环）----
            if (pc == 32'h0000_007C) begin
                probe_loop = probe_loop + 1;
                if (instr !== 32'hFF18_5CE3) fail("E.instr != 0xFF185CE3 (bge x16,x17,-8)");
                if (u_cpu.branch_op !== 3'b100) fail("E.branch_op != BR_BGE(100)");
                if (u_cpu.imm !== 32'hFFFF_FFF8) fail("E.imm != -8 (符号扩展)");
                if (alu_y !== 32'h0000_0074) fail("E.alu_y != 0x74 (pc-8 回跳目标)");
                if (u_cpu.branch_taken === 1'b1) begin
                    probe_loop_taken = probe_loop_taken + 1;
                    if (u_cpu.pc_next !== 32'h0000_0074) fail("E.pc_next != 0x74 (命中回跳)");
                end else if (u_cpu.branch_taken === 1'b0) begin
                    probe_loop_not = probe_loop_not + 1;
                    if (u_cpu.pc_next !== 32'h0000_0080) fail("E.pc_next != 0x80 (落空退出)");
                end else begin
                    fail("E.branch_taken 为 X/Z");
                end
            end
        end
    end

    // ---------------- 主流程 ----------------
    initial begin
        errors = 0; idx = 0;
        probe_blt = 0; probe_bge_nt = 0; probe_blt_eq_nt = 0; probe_bge_eq = 0;
        probe_loop = 0; probe_loop_taken = 0; probe_loop_not = 0; probe_skipped = 0;

        // 0x00: addi x1, x0, -1     -> x1 = 0xFFFF_FFFF（-1）
        u_cpu.u_imem.mem[idx] = enc_i(12'hFFF, 5'd0, 3'b000, 5'd1, 7'b0010011); idx = idx + 1;
        // 0x04: addi x2, x0, 1      -> x2 = 0x0000_0001（+1）
        u_cpu.u_imem.mem[idx] = enc_i(12'h001, 5'd0, 3'b000, 5'd2, 7'b0010011); idx = idx + 1;
        // 0x08: blt  x1, x2, +8     -> E1：-1 < +1，命中 → 跳过 0x0C
        u_cpu.u_imem.mem[idx] = enc_b(8, 5'd1, 5'd2, 3'b100);                    idx = idx + 1;
        // 0x0C: addi x3, x0, 99     -> 被跳过（x3 必须保持 0）
        u_cpu.u_imem.mem[idx] = enc_i(12'h063, 5'd0, 3'b000, 5'd3, 7'b0010011); idx = idx + 1;
        // 0x10: bge  x1, x2, +8     -> E1：-1 >= +1 不成立，落空 → 执行 0x14
        u_cpu.u_imem.mem[idx] = enc_b(8, 5'd1, 5'd2, 3'b101);                    idx = idx + 1;
        // 0x14: addi x4, x0, 7      -> x4 = 7（证明落空后确实往下走）
        u_cpu.u_imem.mem[idx] = enc_i(12'h007, 5'd0, 3'b000, 5'd4, 7'b0010011); idx = idx + 1;
        // 0x18: blt  x1, x1, +8     -> E2：相等，blt 不跳 → 执行 0x1C
        u_cpu.u_imem.mem[idx] = enc_b(8, 5'd1, 5'd1, 3'b100);                    idx = idx + 1;
        // 0x1C: addi x5, x0, 5      -> x5 = 5
        u_cpu.u_imem.mem[idx] = enc_i(12'h005, 5'd0, 3'b000, 5'd5, 7'b0010011); idx = idx + 1;
        // 0x20: bge  x1, x1, +8     -> E2：相等，bge 必须跳 → 跳过 0x24
        u_cpu.u_imem.mem[idx] = enc_b(8, 5'd1, 5'd1, 3'b101);                    idx = idx + 1;
        // 0x24: addi x6, x0, 77     -> 被跳过（x6 必须保持 0）
        u_cpu.u_imem.mem[idx] = enc_i(12'h04D, 5'd0, 3'b000, 5'd6, 7'b0010011); idx = idx + 1;
        // 0x28: blt  x2, x1, +8     -> +1 < -1 不成立 → 落空 → 执行 0x2C
        u_cpu.u_imem.mem[idx] = enc_b(8, 5'd2, 5'd1, 3'b100);                    idx = idx + 1;
        // 0x2C: addi x7, x0, 3      -> x7 = 3
        u_cpu.u_imem.mem[idx] = enc_i(12'h003, 5'd0, 3'b000, 5'd7, 7'b0010011); idx = idx + 1;
        // 0x30: bge  x2, x1, +8     -> +1 >= -1 成立 → 命中 → 跳过 0x34
        u_cpu.u_imem.mem[idx] = enc_b(8, 5'd2, 5'd1, 3'b101);                    idx = idx + 1;
        // 0x34: addi x8, x0, 88     -> 被跳过（x8 必须保持 0）
        u_cpu.u_imem.mem[idx] = enc_i(12'h058, 5'd0, 3'b000, 5'd8, 7'b0010011);  idx = idx + 1;
        // 0x38: blt  x1, x2, +8     -> 命中 → 跳过 0x3C 的 store
        u_cpu.u_imem.mem[idx] = enc_b(8, 5'd1, 5'd2, 3'b100);                    idx = idx + 1;
        // 0x3C: sw   x2, 0x80(x0)   -> E3：被跳过的 store，内存字 32 必须仍为 0
        u_cpu.u_imem.mem[idx] = enc_s(12'h080, 5'd2, 5'd0, 3'b010);             idx = idx + 1;
        // 0x40: lw   x9, 0x80(x0)   -> x9 = 0（读到未被改写的字）
        u_cpu.u_imem.mem[idx] = enc_i(12'h080, 5'd0, 3'b010, 5'd9, 7'b0000011);  idx = idx + 1;
        // 0x44: sw   x2, 0x84(x0)   -> 对照组：正常执行一次 store
        u_cpu.u_imem.mem[idx] = enc_s(12'h084, 5'd2, 5'd0, 3'b010);             idx = idx + 1;
        // 0x48: lw   x10, 0x84(x0)  -> x10 = 1（证明 store 通路本身是好的）
        u_cpu.u_imem.mem[idx] = enc_i(12'h084, 5'd0, 3'b010, 5'd10, 7'b0000011); idx = idx + 1;
        // 0x4C: lui  x11, 0x80000   -> x11 = 0x8000_0000（INT_MIN）
        u_cpu.u_imem.mem[idx] = enc_u(20'h80000, 5'd11, 7'b0110111);            idx = idx + 1;
        // 0x50: addi x12, x0, -1    -> x12 = 0xFFFF_FFFF
        u_cpu.u_imem.mem[idx] = enc_i(12'hFFF, 5'd0, 3'b000, 5'd12, 7'b0010011); idx = idx + 1;
        // 0x54: srli x12, x12, 1    -> x12 = 0x7FFF_FFFF（INT_MAX）
        u_cpu.u_imem.mem[idx] = enc_i(12'h001, 5'd12, 3'b101, 5'd12, 7'b0010011); idx = idx + 1;
        // 0x58: blt  x11, x12, +8   -> E4：INT_MIN < INT_MAX → 命中 → 跳过 0x5C
        u_cpu.u_imem.mem[idx] = enc_b(8, 5'd11, 5'd12, 3'b100);                 idx = idx + 1;
        // 0x5C: addi x13, x0, 66    -> 被跳过（x13 保持 0）
        u_cpu.u_imem.mem[idx] = enc_i(12'h042, 5'd0, 3'b000, 5'd13, 7'b0010011); idx = idx + 1;
        // 0x60: bge  x12, x11, +8   -> INT_MAX >= INT_MIN → 命中 → 跳过 0x64
        u_cpu.u_imem.mem[idx] = enc_b(8, 5'd12, 5'd11, 3'b101);                 idx = idx + 1;
        // 0x64: addi x14, x0, 55    -> 被跳过（x14 保持 0）
        u_cpu.u_imem.mem[idx] = enc_i(12'h037, 5'd0, 3'b000, 5'd14, 7'b0010011); idx = idx + 1;
        // 0x68: addi x15, x0, 0     -> sum = 0
        u_cpu.u_imem.mem[idx] = enc_i(12'h000, 5'd0, 3'b000, 5'd15, 7'b0010011); idx = idx + 1;
        // 0x6C: addi x16, x0, 5     -> limit = 5
        u_cpu.u_imem.mem[idx] = enc_i(12'h005, 5'd0, 3'b000, 5'd16, 7'b0010011); idx = idx + 1;
        // 0x70: addi x17, x0, 1     -> i = 1
        u_cpu.u_imem.mem[idx] = enc_i(12'h001, 5'd0, 3'b000, 5'd17, 7'b0010011); idx = idx + 1;
        // 0x74: add  x15, x15, x17  -> sum += i
        u_cpu.u_imem.mem[idx] = enc_r(7'b0000000, 5'd17, 5'd15, 3'b000, 5'd15); idx = idx + 1;
        // 0x78: addi x17, x17, 1    -> i++
        u_cpu.u_imem.mem[idx] = enc_i(12'h001, 5'd17, 3'b000, 5'd17, 7'b0010011); idx = idx + 1;
        // 0x7C: bge  x16, x17, -8   -> E5：limit >= i 时回跳 0x74
        u_cpu.u_imem.mem[idx] = enc_b(-8, 5'd16, 5'd17, 3'b101);                idx = idx + 1;
        // 0x80: ebreak 停机
        u_cpu.u_imem.mem[idx] = 32'h0010_0073;                                   idx = idx + 1;
        // 0x84: addi x18, x0, 42    -> 停机后不应执行
        u_cpu.u_imem.mem[idx] = enc_i(12'h02A, 5'd0, 3'b000, 5'd18, 7'b0010011); idx = idx + 1;

        rst_n = 1'b0;
        #22;
        rst_n = 1'b1;

        repeat (80) @(posedge clk);
        #1;

        // ---- 探针：必须命中，且被跳过的 pc 一次都没执行 ----
        if (probe_blt        !== 1) fail("probe_blt: pc=0x08 未命中一次");
        if (probe_bge_nt     !== 1) fail("probe_bge_nt: pc=0x10 未命中一次");
        if (probe_blt_eq_nt  !== 1) fail("probe_blt_eq_nt: pc=0x18 未命中一次");
        if (probe_bge_eq     !== 1) fail("probe_bge_eq: pc=0x20 未命中一次");
        if (probe_loop       !== 5) fail("probe_loop: pc=0x7C 应命中 5 次（循环 5 轮）");
        if (probe_loop_taken !== 4) fail("probe_loop_taken: bge 应命中回跳 4 次");
        if (probe_loop_not   !== 1) fail("probe_loop_not: bge 应落空 1 次退出");
        if (probe_skipped    !== 0) fail("probe_skipped: 被跳过的指令竟被执行到");

        // ---- E1 负数 vs 正数 ----
        chk_reg(5'd1,  32'hFFFF_FFFF, "E1_x1_-1");
        chk_reg(5'd2,  32'h0000_0001, "E1_x2_+1");
        chk_reg(5'd3,  32'h0000_0000, "E1_blt_taken_skip_x3");
        chk_reg(5'd4,  32'h0000_0007, "E1_bge_not_taken_x4");
        // ---- E2 相等 ----
        chk_reg(5'd5,  32'h0000_0005, "E2_blt_equal_not_taken_x5");
        chk_reg(5'd6,  32'h0000_0000, "E2_bge_equal_taken_skip_x6");
        chk_reg(5'd7,  32'h0000_0003, "E2_blt_not_taken_1v-1_x7");
        chk_reg(5'd8,  32'h0000_0000, "E2_bge_taken_skip_x8");
        // ---- E3 副作用 ----
        chk_reg(5'd9,  32'h0000_0000, "E3_skipped_sw_read_zero");
        chk_reg(5'd10, 32'h0000_0001, "E3_control_sw_reads_one");
        chk_mem(32,    32'h0000_0000, "E3_dmem_word32_untouched");
        chk_mem(33,    32'h0000_0001, "E3_dmem_word33_written");
        // ---- E4 极值 ----
        chk_reg(5'd11, 32'h8000_0000, "E4_INT_MIN");
        chk_reg(5'd12, 32'h7FFF_FFFF, "E4_INT_MAX");
        chk_reg(5'd13, 32'h0000_0000, "E4_blt_INTMIN_taken_skip_x13");
        chk_reg(5'd14, 32'h0000_0000, "E4_bge_INTMAX_taken_skip_x14");
        // ---- E5 循环 ----
        chk_reg(5'd15, 32'd15,        "E5_sum_1to5");
        chk_reg(5'd16, 32'd5,         "E5_limit");
        chk_reg(5'd17, 32'd6,         "E5_i_after_loop");
        // ---- 停机 ----
        chk_reg(5'd18, 32'h0000_0000, "after_ebreak_not_executed");
        if (pc !== 32'h0000_0080) begin
            $display("FAIL [halt_pc]: pc=0x%08h exp=0x00000080", pc);
            errors = errors + 1;
        end

        $display("probe: blt=%0d bge_nt=%0d blt_eq_nt=%0d bge_eq=%0d loop=%0d(taken=%0d/not=%0d) skipped=%0d",
                 probe_blt, probe_bge_nt, probe_blt_eq_nt, probe_bge_eq,
                 probe_loop, probe_loop_taken, probe_loop_not, probe_skipped);
        $display("  x1=%08h x2=%08h x3=%08h x4=%08h x5=%08h x6=%08h x7=%08h x8=%08h",
                 u_cpu.u_regfile.regs[1], u_cpu.u_regfile.regs[2], u_cpu.u_regfile.regs[3],
                 u_cpu.u_regfile.regs[4], u_cpu.u_regfile.regs[5], u_cpu.u_regfile.regs[6],
                 u_cpu.u_regfile.regs[7], u_cpu.u_regfile.regs[8]);
        $display("  x9=%08h x10=%08h x11=%08h x12=%08h x13=%08h x14=%08h",
                 u_cpu.u_regfile.regs[9], u_cpu.u_regfile.regs[10], u_cpu.u_regfile.regs[11],
                 u_cpu.u_regfile.regs[12], u_cpu.u_regfile.regs[13], u_cpu.u_regfile.regs[14]);
        $display("  x15=%0d x16=%0d x17=%0d x18=%0d dmem[32]=%08h dmem[33]=%08h pc=%08h",
                 u_cpu.u_regfile.regs[15], u_cpu.u_regfile.regs[16], u_cpu.u_regfile.regs[17],
                 u_cpu.u_regfile.regs[18], u_cpu.u_dmem.mem[32], u_cpu.u_dmem.mem[33], pc);

        if (errors == 0)
            $display("=== tb_r2_07_blt_bge PASS: 0 error ===");
        else
            $display("=== tb_r2_07_blt_bge FAIL: %0d error ===", errors);
        $finish;
    end

endmodule
