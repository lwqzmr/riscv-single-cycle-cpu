//==========================================================
// 文件名  : tb_hazard_unit.v
// 模块名  : tb_hazard_unit
// 功能    : hazard_unit 单元自检 —— 19 组激励 × 4 个输出 = 76 项检查
//           覆盖 Load-Use 命中、x0 保护、rs2 掩码、冲刷优先级
// 作者    : 刘濮源（03）
// 日期    : 2026-12-27
// 运行    : xvlog hazard_unit.v tb_hazard_unit.v
//           xelab tb_hazard_unit -s sim
//           xsim sim -R
// 说明    : 仿真同时 dump VCD，供 r3_waveforms/ 渲染波形截图
//==========================================================
`timescale 1ns / 1ps

module tb_hazard_unit;

    reg         ex_is_load;
    reg  [4:0]  ex_rd;
    reg  [4:0]  id_rs1;
    reg  [4:0]  id_rs2;
    reg         id_uses_rs1;
    reg         id_uses_rs2;
    reg         ex_redirect;
    reg         ex_halt;
    reg         halted_reg;

    wire        pc_stall;
    wire        if_id_stall;
    wire        if_id_flush;
    wire        id_ex_flush;

    integer     errors;
    integer     checks;
    integer     case_no;

    hazard_unit u_dut (
        .ex_is_load  (ex_is_load),
        .ex_rd       (ex_rd),
        .id_rs1      (id_rs1),
        .id_rs2      (id_rs2),
        .id_uses_rs1 (id_uses_rs1),
        .id_uses_rs2 (id_uses_rs2),
        .ex_redirect (ex_redirect),
        .ex_halt     (ex_halt),
        .halted_reg  (halted_reg),
        .pc_stall    (pc_stall),
        .if_id_stall (if_id_stall),
        .if_id_flush (if_id_flush),
        .id_ex_flush (id_ex_flush)
    );

    // 波形 dump（供 r3_waveforms/ 渲染 PNG，不参与检查）
    initial begin
        $dumpfile("hazard_unit.vcd");
        $dumpvars(0, tb_hazard_unit);
    end

    // 给 9 个输入赋一组激励
    task drive;
        input       i_load;
        input [4:0] i_rd;
        input [4:0] i_rs1;
        input [4:0] i_rs2;
        input       i_u1;
        input       i_u2;
        input       i_redir;
        input       i_halt;
        input       i_hreg;
        begin
            ex_is_load  = i_load;
            ex_rd       = i_rd;
            id_rs1      = i_rs1;
            id_rs2      = i_rs2;
            id_uses_rs1 = i_u1;
            id_uses_rs2 = i_u2;
            ex_redirect = i_redir;
            ex_halt     = i_halt;
            halted_reg  = i_hreg;
        end
    endtask

    // 比对 4 个输出（用 !== 连 x 态一起抓），一组 4 项检查
    task chk;
        input [255:0] tag;
        input         e_pc_stall;
        input         e_if_id_stall;
        input         e_if_id_flush;
        input         e_id_ex_flush;
        integer       bad;
        begin
            bad = 0;
            if (pc_stall    !== e_pc_stall)    bad = bad + 1;
            if (if_id_stall !== e_if_id_stall) bad = bad + 1;
            if (if_id_flush !== e_if_id_flush) bad = bad + 1;
            if (id_ex_flush !== e_id_ex_flush) bad = bad + 1;

            checks = checks + 4;

            if (bad == 0) begin
                $display("PASS  [%0s] pc_stall=%b if_id_stall=%b if_id_flush=%b id_ex_flush=%b",
                         tag, pc_stall, if_id_stall, if_id_flush, id_ex_flush);
            end else begin
                $display("FAIL  [%0s] got %b%b%b%b  exp %b%b%b%b",
                         tag, pc_stall, if_id_stall, if_id_flush, id_ex_flush,
                         e_pc_stall, e_if_id_stall, e_if_id_flush, e_id_ex_flush);
                errors = errors + 1;
            end
        end
    endtask

    initial begin
        errors  = 0;
        checks  = 0;
        case_no = 0;

        // 初始静默
        drive(0, 5'd0, 5'd0, 5'd0, 0, 0, 0, 0, 0);
        #1;

        // ---------------- 必测 1：Load-Use 命中 ----------------
        // T01：ex_rd == id_rs1 且 ex_rd != 0
        case_no = 1; drive(1, 5'd5, 5'd5, 5'd0, 1, 0, 0, 0, 0); #1;
        chk("T01 load_use_rs1", 1, 1, 0, 1); #9;

        // T02：ex_rd == id_rs2 且 ex_rd != 0
        case_no = 2; drive(1, 5'd5, 5'd0, 5'd5, 0, 1, 0, 0, 0); #1;
        chk("T02 load_use_rs2", 1, 1, 0, 1); #9;

        // T03：rs1、rs2 同时命中
        case_no = 3; drive(1, 5'd7, 5'd7, 5'd7, 1, 1, 0, 0, 0); #1;
        chk("T03 load_use_both", 1, 1, 0, 1); #9;

        // ---------------- 必测 2：ex_rd == x0 不停顿 ----------------
        // T04：rd=0 且 rs1=rs2=0 且都 uses=1，仍不能停
        case_no = 4; drive(1, 5'd0, 5'd0, 5'd0, 1, 1, 0, 0, 0); #1;
        chk("T04 ex_rd_x0_no_stall", 0, 0, 0, 0); #9;

        // ---------------- 必测 3：id_uses_rs2 = 0 不假停顿 ----------------
        // T05：rs2 编号碰巧等于 ex_rd，但 ID 指令不读 rs2
        case_no = 5; drive(1, 5'd5, 5'd0, 5'd5, 0, 0, 0, 0, 0); #1;
        chk("T05 uses_rs2_0_no_stall", 0, 0, 0, 0); #9;

        // T06：rs1 编号相等但 id_uses_rs1=0
        case_no = 6; drive(1, 5'd5, 5'd5, 5'd0, 0, 1, 0, 0, 0); #1;
        chk("T06 uses_rs1_0_no_stall", 0, 0, 0, 0); #9;

        // T07：ID 指令两个端口都不读（如 lui / jal）
        case_no = 7; drive(1, 5'd9, 5'd9, 5'd9, 0, 0, 0, 0, 0); #1;
        chk("T07 no_src_regs", 0, 0, 0, 0); #9;

        // ---------------- 必测 4：冲刷优先级高于 Load-Use ----------------
        // T08：仅跳转（无 load-use）
        case_no = 8; drive(0, 5'd0, 5'd0, 5'd0, 0, 0, 1, 0, 0); #1;
        chk("T08 redirect_only", 0, 0, 1, 1); #9;

        // T09：跳转 + Load-Use 同时 -> pc_stall/if_id_stall 让位，pc 要去装目标
        case_no = 9; drive(1, 5'd5, 5'd5, 5'd0, 1, 0, 1, 0, 0); #1;
        chk("T09 redirect_beats_load_use", 0, 0, 1, 1); #9;

        // T10：仅 ex_halt
        case_no = 10; drive(0, 5'd0, 5'd0, 5'd0, 0, 0, 0, 1, 0); #1;
        chk("T10 ex_halt_only", 1, 0, 1, 1); #9;

        // T11：ex_halt + Load-Use
        case_no = 11; drive(1, 5'd5, 5'd5, 5'd0, 1, 0, 0, 1, 0); #1;
        chk("T11 ex_halt_beats_load_use", 1, 0, 1, 1); #9;

        // T12：仅 halted_reg
        case_no = 12; drive(0, 5'd0, 5'd0, 5'd0, 0, 0, 0, 0, 1); #1;
        chk("T12 halted_reg_only", 1, 0, 1, 1); #9;

        // T13：halted_reg + Load-Use
        case_no = 13; drive(1, 5'd5, 5'd5, 5'd5, 1, 1, 0, 0, 1); #1;
        chk("T13 halted_beats_load_use", 1, 0, 1, 1); #9;

        // T14：ex_redirect + ex_halt
        case_no = 14; drive(0, 5'd0, 5'd0, 5'd0, 0, 0, 1, 1, 0); #1;
        chk("T14 redirect_plus_halt", 1, 0, 1, 1); #9;

        // T15：halted_reg + ex_redirect
        case_no = 15; drive(0, 5'd0, 5'd0, 5'd0, 0, 0, 1, 0, 1); #1;
        chk("T15 halted_plus_redirect", 1, 0, 1, 1); #9;

        // ---------------- 其他边界 ----------------
        // T16：ex_rd = 31 最大值命中
        case_no = 16; drive(1, 5'd31, 5'd31, 5'd0, 1, 0, 0, 0, 0); #1;
        chk("T16 ex_rd_31_hit", 1, 1, 0, 1); #9;

        // T17：ex_is_load = 0（不是 load），编号全同也不能停
        case_no = 17; drive(0, 5'd5, 5'd5, 5'd5, 1, 1, 0, 0, 0); #1;
        chk("T17 not_load_no_stall", 0, 0, 0, 0); #9;

        // T18：load 但 rs 都不匹配
        case_no = 18; drive(1, 5'd5, 5'd4, 5'd6, 1, 1, 0, 0, 0); #1;
        chk("T18 load_rd_mismatch", 0, 0, 0, 0); #9;

        // T19：源寄存器是 x0（编号 0），ex_rd=1，不构成依赖
        case_no = 19; drive(1, 5'd1, 5'd0, 5'd0, 1, 1, 0, 0, 0); #1;
        chk("T19 src_x0_no_dep", 0, 0, 0, 0); #9;

        $display("--------------------------------------------------");
        $display("total checks: %0d signals (%0d cases x 4)", checks, checks / 4);

        if (errors == 0)
            $display("=== tb_hazard_unit PASS: 0 error ===");
        else
            $display("=== tb_hazard_unit FAIL: %0d error ===", errors);

        $finish;
    end

endmodule
