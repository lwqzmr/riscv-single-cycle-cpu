//==========================================================
// 文件名  : tb_imm_gen.v
// 模块名  : tb_imm_gen
// 功能    : imm_gen 自测平台（作业版，作者自写）
// 作者    : 李智鹏（04）
// 日期    : 2026-12-14
// 说明    : 分两层验证，两层互相独立：
//           L1 真实机器码硬期望 —— 9 条来自真实汇编输出的编码，期望值写死，
//              用来锚住"位序理解"本身对不对（防止编码器和解码器一起错还自洽）；
//           L2 编码器往返穷举 —— 按 ISA 位域独立写四个编码函数，
//              把立即数编成指令喂给 DUT，再比对还原值是否等于原值。
//              I/S/B 三型各穷举全部 4096 种编码，J 型穷举全部 2^20 种。
//              这一层不需要人工列期望值，因此不可能"改期望凑绿"。
// 判据    : 末行输出 === tb_imm_gen PASS: 0 error ===
// 注意    : 比较一律用 !== ，x / z 态也会被判失败，不会静默放过。
//==========================================================
`timescale 1ns / 1ps

module tb_imm_gen;

    reg  [31:0] instr;
    reg  [1:0]  imm_sel;
    wire [31:0] imm;

    integer err_cnt;      // 全局错误数
    integer lay_err;      // 当前这一层的错误数
    integer shown;        // 本层已打印的失败条数（最多打 5 条，防止刷屏）

    localparam [1:0] IMM_I = 2'b00,
                     IMM_S = 2'b01,
                     IMM_B = 2'b10,
                     IMM_J = 2'b11;

    imm_gen u_dut (
        .instr   (instr),
        .imm_sel (imm_sel),
        .imm     (imm)
    );

    //----------------------------------------------------------
    // 单次比对：不相等就计数并打印，不相等判断用 !==
    //----------------------------------------------------------
    task chk;
        input [255:0] name;
        input [31:0]  exp;
        begin
            if (imm !== exp) begin
                err_cnt = err_cnt + 1;
                lay_err = lay_err + 1;
                if (shown < 5) begin
                    shown = shown + 1;
                    $display("  FAIL: %0s   got=0x%08h (%0d)  exp=0x%08h (%0d)",
                             name, imm, $signed(imm), exp, $signed(exp));
                end
            end
        end
    endtask

    //----------------------------------------------------------
    // 四个编码函数：按 ISA 位域把立即数编回指令，与 DUT 的实现完全独立
    // 无关字段（rd / rs1 / rs2 / funct3）故意填非零值，
    // 这样一旦位序错位，立即数会串到别的字段上，立刻暴露
    //----------------------------------------------------------
    function [31:0] enc_i;                 // addi：imm[11:0] 连续放在 [31:20]
        input [11:0] imm12;
        begin
            enc_i = {imm12, 5'd7, 3'b000, 5'd5, 7'b0010011};
        end
    endfunction

    function [31:0] enc_s;                 // sw：imm 劈成 [11:5] 与 [4:0] 两段
        input [11:0] imm12;
        begin
            enc_s = {imm12[11:5], 5'd9, 5'd7, 3'b010, imm12[4:0], 7'b0100011};
        end
    endfunction

    function [31:0] enc_b;                 // beq：imm[0] 不存，拼在 [11:8]/[7]/[31]
        input [12:0] imm13;
        begin
            enc_b = {imm13[12], imm13[10:5], 5'd9, 5'd7, 3'b000,
                     imm13[4:1], imm13[11], 7'b1100011};
        end
    endfunction

    function [31:0] enc_j;                 // jal：imm[0] 不存，拼在 [19:12]/[20]/[30:21]
        input [20:0] imm21;
        begin
            enc_j = {imm21[20], imm21[10:1], imm21[11], imm21[19:12],
                     5'd5, 7'b1101111};
        end
    endfunction

    //----------------------------------------------------------
    integer      k;
    reg   [11:0] v12;
    reg   [12:0] v13;
    reg   [20:0] v21;

    initial begin
        err_cnt = 0;
        instr   = 32'd0;
        imm_sel = IMM_I;

        //================= L1 真实机器码硬期望 =================
        $display("---- L1 real machine code, hard-coded expectations ----");
        shown = 0; lay_err = 0;

        instr = 32'h0050_0093; imm_sel = IMM_I; #1; chk("addi x1,x0,5",    32'h0000_0005);
        instr = 32'hFFF0_0293; imm_sel = IMM_I; #1; chk("addi x5,x0,-1",   32'hFFFF_FFFF);
        instr = 32'hFFC3_A303; imm_sel = IMM_I; #1; chk("lw   x6,-4(x7)",  32'hFFFF_FFFC);
        instr = 32'h0030_2023; imm_sel = IMM_S; #1; chk("sw   x3,0(x0)",   32'h0000_0000);
        instr = 32'h0084_A623; imm_sel = IMM_S; #1; chk("sw   x8,12(x9)",  32'h0000_000C);
        instr = 32'h0020_8463; imm_sel = IMM_B; #1; chk("beq  x1,x2,8",    32'h0000_0008);
        instr = 32'hFE20_88E3; imm_sel = IMM_B; #1; chk("beq  x1,x2,-16",  32'hFFFF_FFF0);
        instr = 32'h0080_00EF; imm_sel = IMM_J; #1; chk("jal  x1,8",       32'h0000_0008);
        instr = 32'h801F_F06F; imm_sel = IMM_J; #1; chk("jal  x0,-2048",   32'hFFFF_F800);

        $display("  L1: 9 vectors, %0d error", lay_err);

        //================= L2 I 型穷举 =================
        $display("---- L2 encoder round-trip, exhaustive ----");
        shown = 0; lay_err = 0;
        for (k = 0; k < 4096; k = k + 1) begin
            v12   = k[11:0];
            instr = enc_i(v12);
            imm_sel = IMM_I; #1;
            if (imm !== {{20{v12[11]}}, v12}) begin
                err_cnt = err_cnt + 1; lay_err = lay_err + 1;
                if (shown < 5) begin
                    shown = shown + 1;
                    $display("  FAIL(i) imm=0x%03h got=0x%08h", v12, imm);
                end
            end
        end
        $display("  I-type   4096 encodings : %0d error", lay_err);

        //================= L2 S 型穷举 =================
        shown = 0; lay_err = 0;
        for (k = 0; k < 4096; k = k + 1) begin
            v12   = k[11:0];
            instr = enc_s(v12);
            imm_sel = IMM_S; #1;
            if (imm !== {{20{v12[11]}}, v12}) begin
                err_cnt = err_cnt + 1; lay_err = lay_err + 1;
                if (shown < 5) begin
                    shown = shown + 1;
                    $display("  FAIL(s) imm=0x%03h got=0x%08h", v12, imm);
                end
            end
        end
        $display("  S-type   4096 encodings : %0d error", lay_err);

        //================= L2 B 型穷举（imm[0] 恒 0，共 2^12 种）=================
        shown = 0; lay_err = 0;
        for (k = 0; k < 4096; k = k + 1) begin
            v13   = {k[11:0], 1'b0};
            instr = enc_b(v13);
            imm_sel = IMM_B; #1;
            if (imm !== {{19{v13[12]}}, v13}) begin
                err_cnt = err_cnt + 1; lay_err = lay_err + 1;
                if (shown < 5) begin
                    shown = shown + 1;
                    $display("  FAIL(b) imm=0x%04h got=0x%08h", v13, imm);
                end
            end
        end
        $display("  B-type   4096 encodings : %0d error", lay_err);

        //================= L2 J 型穷举（imm[0] 恒 0，共 2^20 种）=================
        shown = 0; lay_err = 0;
        for (k = 0; k < 1048576; k = k + 1) begin
            v21   = {k[19:0], 1'b0};
            instr = enc_j(v21);
            imm_sel = IMM_J; #1;
            if (imm !== {{11{v21[20]}}, v21}) begin
                err_cnt = err_cnt + 1; lay_err = lay_err + 1;
                if (shown < 5) begin
                    shown = shown + 1;
                    $display("  FAIL(j) imm=0x%05h got=0x%08h", v21, imm);
                end
            end
        end
        $display("  J-type 1048576 encodings: %0d error", lay_err);

        //================= 各型极值点名 =================
        // 穷举已经覆盖到，这里再单独点名，方便在报告/答辩里指给老师看
        $display("---- extreme values, named ----");
        shown = 0; lay_err = 0;

        instr = enc_i(12'h800); imm_sel = IMM_I; #1; chk("I 下界 -2048",  32'hFFFF_F800);
        instr = enc_i(12'h7FF); imm_sel = IMM_I; #1; chk("I 上界  2047",  32'h0000_07FF);
        instr = enc_s(12'h800); imm_sel = IMM_S; #1; chk("S 下界 -2048",  32'hFFFF_F800);
        instr = enc_s(12'h7FF); imm_sel = IMM_S; #1; chk("S 上界  2047",  32'h0000_07FF);
        instr = enc_b(13'h1000); imm_sel = IMM_B; #1; chk("B 下界 -4096", 32'hFFFF_F000);
        instr = enc_b(13'h0FFE); imm_sel = IMM_B; #1; chk("B 上界  4094", 32'h0000_0FFE);
        instr = enc_j(21'h100000); imm_sel = IMM_J; #1; chk("J 下界 -1048576", 32'hFFF0_0000);
        instr = enc_j(21'h0FFFFE); imm_sel = IMM_J; #1; chk("J 上界  1048574", 32'h000F_FFFE);
        instr = enc_i(12'h000); imm_sel = IMM_I; #1; chk("I 零",          32'h0000_0000);
        instr = enc_j(21'h000000); imm_sel = IMM_J; #1; chk("J 零",       32'h0000_0000);

        $display("  10 extreme vectors: %0d error", lay_err);

        //================= 结论 =================
        if (err_cnt == 0)
            $display("=== tb_imm_gen PASS: 0 error ===");
        else
            $display("=== tb_imm_gen FAIL: %0d error ===", err_cnt);

        $finish;
    end

endmodule
