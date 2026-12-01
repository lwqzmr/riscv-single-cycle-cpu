//==========================================================
// 文件名  : tb_decoder.v
// 模块名  : tb_decoder
// 功能    : decoder 单元测试：10 条指令 + 非法指令的 8 个控制信号
// 作者    : 员工四（独立全流程）
// 日期    : 2026-12-01
// 预期    : 与 docs/research_notes.md 表 3 逐行一致；
//           非法指令全部回安全值；jal x0 仍 reg_we=1（由 regfile 丢弃写）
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

    decoder u_decoder (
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

    task check_ctrl;
        input [127:0] name;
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

            if (bad != 0) begin
                $display("FAIL: %0s", name);
                $display("      got reg_we=%b mem_we=%b wb=%b imm=%b alu=%b bsel=%b br=%b jump=%b",
                         reg_we, mem_we, wb_sel, imm_sel, alu_op, alu_b_sel, branch_op, jump);
                $display("      exp reg_we=%b mem_we=%b wb=%b imm=%b alu=%b bsel=%b br=%b jump=%b",
                         e_reg_we, e_mem_we, e_wb_sel, e_imm_sel, e_alu_op, e_alu_b_sel, e_branch_op, e_jump);
                err_cnt = err_cnt + 1;
            end else begin
                $display("PASS: %0s", name);
            end
        end
    endtask

    initial begin
        err_cnt = 0;

        // addi x1, x0, 5
        instr = 32'h0050_0093; #1;
        check_ctrl("addi", 1, 0, 2'b00, 2'b00, 3'b000, 1, 2'b00, 0);

        // add x3, x1, x2
        instr = 32'h0020_81B3; #1;
        check_ctrl("add", 1, 0, 2'b00, 2'b00, 3'b000, 0, 2'b00, 0);

        // sub x3, x1, x2
        instr = 32'h4020_81B3; #1;
        check_ctrl("sub", 1, 0, 2'b00, 2'b00, 3'b001, 0, 2'b00, 0);

        // and x3, x1, x2
        instr = 32'h0020_F1B3; #1;
        check_ctrl("and", 1, 0, 2'b00, 2'b00, 3'b010, 0, 2'b00, 0);

        // or x3, x1, x2
        instr = 32'h0020_E1B3; #1;
        check_ctrl("or", 1, 0, 2'b00, 2'b00, 3'b011, 0, 2'b00, 0);

        // lw x6, -4(x7)
        instr = 32'hFFC3_A303; #1;
        check_ctrl("lw", 1, 0, 2'b01, 2'b00, 3'b000, 1, 2'b00, 0);

        // sw x3, 0(x0)
        instr = 32'h0030_2023; #1;
        check_ctrl("sw", 0, 1, 2'b00, 2'b01, 3'b000, 1, 2'b00, 0);

        // beq x1, x2, 8
        instr = 32'h0020_8463; #1;
        check_ctrl("beq", 0, 0, 2'b00, 2'b10, 3'b000, 1, 2'b01, 0);

        // bne x3, x4, 2046
        instr = 32'h7E41_9F63; #1;
        check_ctrl("bne", 0, 0, 2'b00, 2'b10, 3'b000, 1, 2'b10, 0);

        // jal x1, 8
        instr = 32'h0080_00EF; #1;
        check_ctrl("jal", 1, 0, 2'b10, 2'b11, 3'b000, 1, 2'b00, 1);

        // jal x0, 8：rd=0 由 regfile 保护，decoder 仍给 reg_we=1
        instr = 32'h0080_006F; #1;
        check_ctrl("jal x0（regfile 丢弃写）", 1, 0, 2'b10, 2'b11, 3'b000, 1, 2'b00, 1);

        // 非法指令必须全部回安全值
        instr = 32'hFFFF_FFFF; #1;
        check_ctrl("非法指令", 0, 0, 2'b00, 2'b00, 3'b000, 0, 2'b00, 0);

        // R 型里 funct7 非法的 add 不能被当成 add
        instr = 32'h0220_81B3; #1;
        check_ctrl("非法 funct7", 0, 0, 2'b00, 2'b00, 3'b000, 0, 2'b00, 0);

        if (err_cnt == 0)
            $display("=== tb_decoder PASS: 0 error ===");
        else
            $display("=== tb_decoder FAIL: %0d error ===", err_cnt);

        $finish;
    end

endmodule
