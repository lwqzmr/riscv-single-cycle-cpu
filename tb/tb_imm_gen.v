//==========================================================
// 文件名  : tb_imm_gen.v
// 模块名  : tb_imm_gen
// 功能    : imm_gen 单元测试：用 research_notes 表 2.2 的 15 条机器码回代
// 作者    : 员工四（独立全流程）
// 日期    : 2026-12-01
// 预期    : 每条立即数还原值与表 2.2 完全一致，含负数与 B/J 边界值
//==========================================================
`timescale 1ns / 1ps

module tb_imm_gen;

    reg  [31:0] instr;
    reg  [1:0]  imm_sel;
    wire [31:0] imm;

    integer err_cnt;

    imm_gen u_imm_gen (
        .instr   (instr),
        .imm_sel (imm_sel),
        .imm     (imm)
    );

    task check;
        input [127:0] name;
        input [31:0]  got;
        input [31:0]  exp;
        begin
            if (got !== exp) begin
                $display("FAIL: %0s  got=0x%08X (%0d)  exp=0x%08X (%0d)",
                         name, got, $signed(got), exp, $signed(exp));
                err_cnt = err_cnt + 1;
            end else begin
                $display("PASS: %0s  = 0x%08X (%0d)", name, got, $signed(got));
            end
        end
    endtask

    initial begin
        err_cnt = 0;

        // ---- I 型 ----
        instr = 32'h0050_0093; imm_sel = 2'b00; #1;
        check("addi x1,x0,5", imm, 32'd5);

        instr = 32'h0030_0113; imm_sel = 2'b00; #1;
        check("addi x2,x0,3", imm, 32'd3);

        instr = 32'h0080_0093; imm_sel = 2'b00; #1;
        check("addi x1,x0,8", imm, 32'd8);

        instr = 32'h0000_0013; imm_sel = 2'b00; #1;
        check("nop", imm, 32'd0);

        instr = 32'hFFF0_0293; imm_sel = 2'b00; #1;
        check("addi x5,x0,-1", imm, 32'hFFFF_FFFF);

        instr = 32'hFFC3_A303; imm_sel = 2'b00; #1;
        check("lw x6,-4(x7)", imm, 32'hFFFF_FFFC);

        // ---- S 型 ----
        instr = 32'h0030_2023; imm_sel = 2'b01; #1;
        check("sw x3,0(x0)", imm, 32'd0);

        instr = 32'h0010_2023; imm_sel = 2'b01; #1;
        check("sw x1,0(x0)", imm, 32'd0);

        instr = 32'h0084_A623; imm_sel = 2'b01; #1;
        check("sw x8,12(x9)", imm, 32'd12);

        // ---- B 型 ----
        instr = 32'h0020_8463; imm_sel = 2'b10; #1;
        check("beq x1,x2,8", imm, 32'd8);

        instr = 32'hFE20_88E3; imm_sel = 2'b10; #1;
        check("beq x1,x2,-16", imm, 32'hFFFF_FFF0);

        instr = 32'h7E41_9F63; imm_sel = 2'b10; #1;
        check("bne x3,x4,2046", imm, 32'd2046);

        // ---- J 型 ----
        instr = 32'h0080_00EF; imm_sel = 2'b11; #1;
        check("jal x1,8", imm, 32'd8);

        instr = 32'h801F_F06F; imm_sel = 2'b11; #1;
        check("jal x0,-2048", imm, 32'hFFFF_F800);

        instr = 32'h7FFF_F0EF; imm_sel = 2'b11; #1;
        check("jal x1,1048574", imm, 32'd1_048_574);

        if (err_cnt == 0)
            $display("=== tb_imm_gen PASS: 0 error ===");
        else
            $display("=== tb_imm_gen FAIL: %0d error ===", err_cnt);

        $finish;
    end

endmodule
