//==========================================================
// 文件名  : tb_decoder.v
// 模块名  : tb_decoder
// 功能    : decoder 单元测试，10 条指令 × 8 个控制信号逐条比对，
//           外加 4 个非法/边界用例
// 作者    : 刘濮源（03）
// 日期    : 2026-12-14
// 说明    : 期望值来自 docs/interface.md §4 的译码对照表。
//           比对用 !== 而不是 !=，x / z 态也能被抓出来，
//           否则译码器漏赋值导致的全 x 会假通过。
//==========================================================
`timescale 1ns / 1ps

module tb_decoder;

    reg  [31:0] instr;

    wire        reg_we;
    wire        mem_we;
    wire [1:0]  wb_sel;
    wire [1:0]  imm_sel;
    wire [2:0]  alu_op;
    wire        alu_b_sel;
    wire [1:0]  branch_op;
    wire        jump;

    integer err_cnt;
    integer chk_cnt;

    decoder u_dut (
        .instr     (instr),
        .reg_we    (reg_we),
        .mem_we    (mem_we),
        .wb_sel    (wb_sel),
        .imm_sel   (imm_sel),
        .alu_op    (alu_op),
        .alu_b_sel (alu_b_sel),
        .branch_op (branch_op),
        .jump      (jump)
    );

    // 一次比对 8 个控制信号，任何一个不符就记一次错
    task chk;
        input [255:0] name;
        input         e_reg_we;
        input         e_mem_we;
        input [1:0]   e_wb_sel;
        input [1:0]   e_imm_sel;
        input [2:0]   e_alu_op;
        input         e_alu_b_sel;
        input [1:0]   e_branch_op;
        input         e_jump;
        integer       bad;
        begin
            bad = 0;

            if (reg_we    !== e_reg_we)    bad = bad + 1;
            if (mem_we    !== e_mem_we)    bad = bad + 1;
            if (wb_sel    !== e_wb_sel)    bad = bad + 1;
            if (imm_sel   !== e_imm_sel)   bad = bad + 1;
            if (alu_op    !== e_alu_op)    bad = bad + 1;
            if (alu_b_sel !== e_alu_b_sel) bad = bad + 1;
            if (branch_op !== e_branch_op) bad = bad + 1;
            if (jump      !== e_jump)      bad = bad + 1;

            chk_cnt = chk_cnt + 8;

            if (bad == 0) begin
                $display("PASS  %0s", name);
            end else begin
                $display("FAIL  %0s  (%0d of 8 signals wrong)", name, bad);
                $display("      实际 reg_we=%b mem_we=%b wb_sel=%b imm_sel=%b alu_op=%b alu_b_sel=%b branch_op=%b jump=%b",
                         reg_we, mem_we, wb_sel, imm_sel, alu_op, alu_b_sel, branch_op, jump);
                $display("      期望 reg_we=%b mem_we=%b wb_sel=%b imm_sel=%b alu_op=%b alu_b_sel=%b branch_op=%b jump=%b",
                         e_reg_we, e_mem_we, e_wb_sel, e_imm_sel, e_alu_op, e_alu_b_sel, e_branch_op, e_jump);
                err_cnt = err_cnt + 1;
            end
        end
    endtask

    initial begin
        err_cnt = 0;
        chk_cnt = 0;

        // ---------------- 10 条必备指令 ----------------
        // addi x1, x0, 5
        instr = 32'h0050_0093; #1;
        chk("addi   x1,x0,5", 1, 0, 2'b00, 2'b00, 3'b000, 1, 2'b00, 0);

        // add x3, x1, x2
        instr = 32'h0020_81B3; #1;
        chk("add    x3,x1,x2", 1, 0, 2'b00, 2'b00, 3'b000, 0, 2'b00, 0);

        // sub x3, x1, x2
        instr = 32'h4020_81B3; #1;
        chk("sub    x3,x1,x2", 1, 0, 2'b00, 2'b00, 3'b001, 0, 2'b00, 0);

        // and x3, x1, x2
        instr = 32'h0020_F1B3; #1;
        chk("and    x3,x1,x2", 1, 0, 2'b00, 2'b00, 3'b010, 0, 2'b00, 0);

        // or x3, x1, x2
        instr = 32'h0020_E1B3; #1;
        chk("or     x3,x1,x2", 1, 0, 2'b00, 2'b00, 3'b011, 0, 2'b00, 0);

        // lw x6, -4(x7)
        instr = 32'hFFC3_A303; #1;
        chk("lw     x6,-4(x7)", 1, 0, 2'b01, 2'b00, 3'b000, 1, 2'b00, 0);

        // sw x3, 0(x0)
        instr = 32'h0030_2023; #1;
        chk("sw     x3,0(x0)", 0, 1, 2'b00, 2'b01, 3'b000, 1, 2'b00, 0);

        // beq x1, x2, 8
        instr = 32'h0020_8463; #1;
        chk("beq    x1,x2,8", 0, 0, 2'b00, 2'b10, 3'b000, 1, 2'b01, 0);

        // bne x3, x4, 2046
        instr = 32'h7E41_9F63; #1;
        chk("bne    x3,x4,2046", 0, 0, 2'b00, 2'b10, 3'b000, 1, 2'b10, 0);

        // jal x1, 8
        instr = 32'h0080_00EF; #1;
        chk("jal    x1,8", 1, 0, 2'b10, 2'b11, 3'b000, 1, 2'b00, 1);

        // ---------------- 边界与非法用例 ----------------
        // jal x0, 8：rd=0 由 regfile 丢弃写，decoder 仍应给 reg_we=1
        instr = 32'h0080_006F; #1;
        chk("jal    x0,8 (reg_we still 1)", 1, 0, 2'b10, 2'b11, 3'b000, 1, 2'b00, 1);

        // 全 1：opcode 非法，必须整条回安全值
        instr = 32'hFFFF_FFFF; #1;
        chk("illegal opcode", 0, 0, 2'b00, 2'b00, 3'b000, 0, 2'b00, 0);

        // opcode 是 R 型、funct3=000，但 funct7 非法：不能降级当 add
        instr = 32'h0220_81B3; #1;
        chk("R illegal funct7", 0, 0, 2'b00, 2'b00, 3'b000, 0, 2'b00, 0);

        // opcode 是 R 型、funct3=101（srl，不在 10 条里）：同样不能写寄存器
        instr = 32'h0020_D1B3; #1;
        chk("R illegal funct3", 0, 0, 2'b00, 2'b00, 3'b000, 0, 2'b00, 0);

        $display("--------------------------------------------------");
        $display("total checks: %0d signals (%0d cases x 8)", chk_cnt, chk_cnt / 8);

        if (err_cnt == 0)
            $display("=== tb_decoder PASS: 0 error ===");
        else
            $display("=== tb_decoder FAIL: %0d error ===", err_cnt);

        $finish;
    end

endmodule
