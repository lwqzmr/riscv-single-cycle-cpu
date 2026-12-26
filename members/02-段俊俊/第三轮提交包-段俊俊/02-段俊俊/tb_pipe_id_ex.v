//==========================================================
// 文件名  : tb_pipe_id_ex.v
// 模块名  : tb_pipe_id_ex
// 功能    : pipe_id_ex 单元自测
//           T1~T14 异步复位 / 同步 flush / 19 路透传 / 电平保持
//           T15 32 拍 walking-1 遍历透传  T16 flush 与正常拍交替
// 作者    : 段俊俊（02）
// 日期    : 2026-12-26
// 说明    : 严格 !== 比较，只有 errors==0 才打印 PASS 横幅
//==========================================================
`timescale 1ns / 1ps

module tb_pipe_id_ex;

    // ---- DUT 输入 ----
    reg         clk;
    reg         rst_n;
    reg         flush;
    reg  [31:0] id_pc;
    reg  [31:0] id_pc_plus4;
    reg  [31:0] id_rs1_data;
    reg  [31:0] id_rs2_data;
    reg  [31:0] id_imm;
    reg  [4:0]  id_rs1;
    reg  [4:0]  id_rs2;
    reg  [4:0]  id_rd;
    reg         id_reg_we;
    reg         id_mem_we;
    reg  [1:0]  id_wb_sel;
    reg  [3:0]  id_alu_op;
    reg  [1:0]  id_alu_a_sel;
    reg         id_alu_b_sel;
    reg  [2:0]  id_branch_op;
    reg  [1:0]  id_jump;
    reg  [2:0]  id_mem_op;
    reg  [2:0]  id_mul_op;
    reg         id_halt;

    // ---- DUT 输出 ----
    wire [31:0] ex_pc;
    wire [31:0] ex_pc_plus4;
    wire [31:0] ex_rs1_data;
    wire [31:0] ex_rs2_data;
    wire [31:0] ex_imm;
    wire [4:0]  ex_rs1;
    wire [4:0]  ex_rs2;
    wire [4:0]  ex_rd;
    wire        ex_reg_we;
    wire        ex_mem_we;
    wire [1:0]  ex_wb_sel;
    wire [3:0]  ex_alu_op;
    wire [1:0]  ex_alu_a_sel;
    wire        ex_alu_b_sel;
    wire [2:0]  ex_branch_op;
    wire [1:0]  ex_jump;
    wire [2:0]  ex_mem_op;
    wire [2:0]  ex_mul_op;
    wire        ex_halt;

    // ---- 期望值影子寄存器 ----
    reg  [31:0] exp_pc;
    reg  [31:0] exp_pc_plus4;
    reg  [31:0] exp_rs1_data;
    reg  [31:0] exp_rs2_data;
    reg  [31:0] exp_imm;
    reg  [4:0]  exp_rs1;
    reg  [4:0]  exp_rs2;
    reg  [4:0]  exp_rd;
    reg         exp_reg_we;
    reg         exp_mem_we;
    reg  [1:0]  exp_wb_sel;
    reg  [3:0]  exp_alu_op;
    reg  [1:0]  exp_alu_a_sel;
    reg         exp_alu_b_sel;
    reg  [2:0]  exp_branch_op;
    reg  [1:0]  exp_jump;
    reg  [2:0]  exp_mem_op;
    reg  [2:0]  exp_mul_op;
    reg         exp_halt;

    integer errors;
    integer checks;
    integer err_snap;
    integer i;
    integer case_no;
    reg [31:0]  walk;
    reg [511:0] cur_tag;

    pipe_id_ex u_dut (
        .clk          (clk),
        .rst_n        (rst_n),
        .flush        (flush),
        .id_pc        (id_pc),
        .id_pc_plus4  (id_pc_plus4),
        .id_rs1_data  (id_rs1_data),
        .id_rs2_data  (id_rs2_data),
        .id_imm       (id_imm),
        .id_rs1       (id_rs1),
        .id_rs2       (id_rs2),
        .id_rd        (id_rd),
        .id_reg_we    (id_reg_we),
        .id_mem_we    (id_mem_we),
        .id_wb_sel    (id_wb_sel),
        .id_alu_op    (id_alu_op),
        .id_alu_a_sel (id_alu_a_sel),
        .id_alu_b_sel (id_alu_b_sel),
        .id_branch_op (id_branch_op),
        .id_jump      (id_jump),
        .id_mem_op    (id_mem_op),
        .id_mul_op    (id_mul_op),
        .id_halt      (id_halt),
        .ex_pc        (ex_pc),
        .ex_pc_plus4  (ex_pc_plus4),
        .ex_rs1_data  (ex_rs1_data),
        .ex_rs2_data  (ex_rs2_data),
        .ex_imm       (ex_imm),
        .ex_rs1       (ex_rs1),
        .ex_rs2       (ex_rs2),
        .ex_rd        (ex_rd),
        .ex_reg_we    (ex_reg_we),
        .ex_mem_we    (ex_mem_we),
        .ex_wb_sel    (ex_wb_sel),
        .ex_alu_op    (ex_alu_op),
        .ex_alu_a_sel (ex_alu_a_sel),
        .ex_alu_b_sel (ex_alu_b_sel),
        .ex_branch_op (ex_branch_op),
        .ex_jump      (ex_jump),
        .ex_mem_op    (ex_mem_op),
        .ex_mul_op    (ex_mul_op),
        .ex_halt      (ex_halt)
    );

    initial clk = 1'b0;
    always #5 clk = ~clk;

    initial begin
        $dumpfile("r3_pipe_id_ex.vcd");
        $dumpvars(0, tb_pipe_id_ex);
    end

    // ------------------------------------------------------------------
    // 检查工具：每项 check 自增 checks 计数，严格 !== 比较
    // ------------------------------------------------------------------
    task chk32;
        input [127:0] sig;
        input [31:0]  got;
        input [31:0]  exp;
        begin
            checks = checks + 1;
            if (got !== exp) begin
                errors = errors + 1;
                $display("FAIL [%0s #%0d] %0s got=0x%08h exp=0x%08h", cur_tag, case_no, sig, got, exp);
            end
        end
    endtask

    task chk5;
        input [127:0] sig;
        input [4:0]   got;
        input [4:0]   exp;
        begin
            checks = checks + 1;
            if (got !== exp) begin
                errors = errors + 1;
                $display("FAIL [%0s #%0d] %0s got=%0d exp=%0d", cur_tag, case_no, sig, got, exp);
            end
        end
    endtask

    task chk4;
        input [127:0] sig;
        input [3:0]   got;
        input [3:0]   exp;
        begin
            checks = checks + 1;
            if (got !== exp) begin
                errors = errors + 1;
                $display("FAIL [%0s #%0d] %0s got=%b exp=%b", cur_tag, case_no, sig, got, exp);
            end
        end
    endtask

    task chk3;
        input [127:0] sig;
        input [2:0]   got;
        input [2:0]   exp;
        begin
            checks = checks + 1;
            if (got !== exp) begin
                errors = errors + 1;
                $display("FAIL [%0s #%0d] %0s got=%b exp=%b", cur_tag, case_no, sig, got, exp);
            end
        end
    endtask

    task chk2;
        input [127:0] sig;
        input [1:0]   got;
        input [1:0]   exp;
        begin
            checks = checks + 1;
            if (got !== exp) begin
                errors = errors + 1;
                $display("FAIL [%0s #%0d] %0s got=%b exp=%b", cur_tag, case_no, sig, got, exp);
            end
        end
    endtask

    task chk1;
        input [127:0] sig;
        input         got;
        input         exp;
        begin
            checks = checks + 1;
            if (got !== exp) begin
                errors = errors + 1;
                $display("FAIL [%0s #%0d] %0s got=%b exp=%b", cur_tag, case_no, sig, got, exp);
            end
        end
    endtask

    // ------------------------------------------------------------------
    // 驱动全部 22 个输入
    // ------------------------------------------------------------------
    task drive_all;
        input [31:0] p_pc;
        input [31:0] p_pc4;
        input [31:0] p_rs1d;
        input [31:0] p_rs2d;
        input [31:0] p_imm;
        input [4:0]  p_rs1;
        input [4:0]  p_rs2;
        input [4:0]  p_rd;
        input        p_reg_we;
        input        p_mem_we;
        input [1:0]  p_wb_sel;
        input [3:0]  p_alu_op;
        input [1:0]  p_alu_a_sel;
        input        p_alu_b_sel;
        input [2:0]  p_branch_op;
        input [1:0]  p_jump;
        input [2:0]  p_mem_op;
        input [2:0]  p_mul_op;
        input        p_halt;
        begin
            id_pc        = p_pc;
            id_pc_plus4  = p_pc4;
            id_rs1_data  = p_rs1d;
            id_rs2_data  = p_rs2d;
            id_imm       = p_imm;
            id_rs1       = p_rs1;
            id_rs2       = p_rs2;
            id_rd        = p_rd;
            id_reg_we    = p_reg_we;
            id_mem_we    = p_mem_we;
            id_wb_sel    = p_wb_sel;
            id_alu_op    = p_alu_op;
            id_alu_a_sel = p_alu_a_sel;
            id_alu_b_sel = p_alu_b_sel;
            id_branch_op = p_branch_op;
            id_jump      = p_jump;
            id_mem_op    = p_mem_op;
            id_mul_op    = p_mul_op;
            id_halt      = p_halt;
        end
    endtask

    // ------------------------------------------------------------------
    // 期望值：与当前输入相同 / 气泡态
    // ------------------------------------------------------------------
    task expect_inputs;
        begin
            exp_pc        = id_pc;
            exp_pc_plus4  = id_pc_plus4;
            exp_rs1_data  = id_rs1_data;
            exp_rs2_data  = id_rs2_data;
            exp_imm       = id_imm;
            exp_rs1       = id_rs1;
            exp_rs2       = id_rs2;
            exp_rd        = id_rd;
            exp_reg_we    = id_reg_we;
            exp_mem_we    = id_mem_we;
            exp_wb_sel    = id_wb_sel;
            exp_alu_op    = id_alu_op;
            exp_alu_a_sel = id_alu_a_sel;
            exp_alu_b_sel = id_alu_b_sel;
            exp_branch_op = id_branch_op;
            exp_jump      = id_jump;
            exp_mem_op    = id_mem_op;
            exp_mul_op    = id_mul_op;
            exp_halt      = id_halt;
        end
    endtask

    task expect_bubble;
        begin
            exp_pc        = 32'd0;
            exp_pc_plus4  = 32'd0;
            exp_rs1_data  = 32'd0;
            exp_rs2_data  = 32'd0;
            exp_imm       = 32'd0;
            exp_rs1       = 5'd0;
            exp_rs2       = 5'd0;
            exp_rd        = 5'd0;
            exp_reg_we    = 1'b0;
            exp_mem_we    = 1'b0;
            exp_wb_sel    = 2'b00;
            exp_alu_op    = 4'b0000;
            exp_alu_a_sel = 2'b00;
            exp_alu_b_sel = 1'b0;
            exp_branch_op = 3'b000;
            exp_jump      = 2'b00;
            exp_mem_op    = 3'b010;
            exp_mul_op    = 3'b000;
            exp_halt      = 1'b0;
        end
    endtask

    task check_expect;
        begin
            chk32("ex_pc",        ex_pc,        exp_pc);
            chk32("ex_pc_plus4",  ex_pc_plus4,  exp_pc_plus4);
            chk32("ex_rs1_data",  ex_rs1_data,  exp_rs1_data);
            chk32("ex_rs2_data",  ex_rs2_data,  exp_rs2_data);
            chk32("ex_imm",       ex_imm,       exp_imm);
            chk5 ("ex_rs1",       ex_rs1,       exp_rs1);
            chk5 ("ex_rs2",       ex_rs2,       exp_rs2);
            chk5 ("ex_rd",        ex_rd,        exp_rd);
            chk1 ("ex_reg_we",    ex_reg_we,    exp_reg_we);
            chk1 ("ex_mem_we",    ex_mem_we,    exp_mem_we);
            chk2 ("ex_wb_sel",    ex_wb_sel,    exp_wb_sel);
            chk4 ("ex_alu_op",    ex_alu_op,    exp_alu_op);
            chk2 ("ex_alu_a_sel", ex_alu_a_sel, exp_alu_a_sel);
            chk1 ("ex_alu_b_sel", ex_alu_b_sel, exp_alu_b_sel);
            chk3 ("ex_branch_op", ex_branch_op, exp_branch_op);
            chk2 ("ex_jump",      ex_jump,      exp_jump);
            chk3 ("ex_mem_op",    ex_mem_op,    exp_mem_op);
            chk3 ("ex_mul_op",    ex_mul_op,    exp_mul_op);
            chk1 ("ex_halt",      ex_halt,      exp_halt);
        end
    endtask

    task start_test;
        input [511:0] name;
        begin
            cur_tag  = name;
            err_snap = errors;
        end
    endtask

    task end_test;
        begin
            if (errors == err_snap)
                $display("PASS [%0s] (checks so far=%0d)", cur_tag, checks);
            else
                $display("FAIL [%0s] (errors so far=%0d)", cur_tag, errors);
        end
    endtask

    // ------------------------------------------------------------------
    // 主测试流程
    // ------------------------------------------------------------------
    initial begin
        errors = 0;
        checks = 0;
        case_no = 0;
        flush = 1'b0;
        rst_n = 1'b0;

        // V_A：全部 32 位与全部控制位几乎全 1（T1 复位期间先灌入做干扰）
        drive_all(
            32'h1234_5678, 32'h1234_567C, 32'hDEAD_BEEF, 32'hCAFE_BABE,
            32'h8000_0FFF, 5'd31, 5'd15, 5'd7,
            1'b1, 1'b1, 2'b11, 4'b1111, 2'b11, 1'b1, 3'b111, 2'b11,
            3'b111, 3'b111, 1'b1
        );

        // T1: t=0 上电 rst_n=0，无时钟沿，异步复位立刻让 19 路输出进入气泡态
        start_test("T1_async_reset_no_clk");
        #1;
        expect_bubble;
        check_expect;
        end_test;

        // T2: 复位保持期间（t=2）换一套输入，输出仍是气泡态
        drive_all(
            32'h0000_1000, 32'h0000_1004, 32'h1111_1111, 32'h2222_2222,
            32'h0000_0333, 5'd1, 5'd2, 5'd3,
            1'b1, 1'b0, 2'b01, 4'b0010, 2'b00, 1'b0, 3'b010, 2'b01,
            3'b101, 3'b011, 1'b0
        );
        start_test("T2_reset_holds_ignores_inputs");
        #1;
        expect_bubble;
        check_expect;
        end_test;

        // T3: t=2 释放复位（时钟仍为低），到 t=3 第一个上升沿前不得锁存
        rst_n = 1'b1;
        start_test("T3_no_latch_before_posedge");
        #1;
        expect_bubble;
        check_expect;
        end_test;

        // T4: t=5 第一个上升沿，把 V_B 全部 19 路原样锁存
        start_test("T4_capture_after_reset");
        @(posedge clk);
        #1;
        expect_inputs;
        check_expect;
        end_test;

        // T5: t=6 拍中换成 V_C，到 t=8 输出仍保持上一个上升沿的 V_B
        drive_all(
            32'hA5A5_5A5A, 32'h5A5A_A5A4, 32'h0F0F_F0F0, 32'hF0F0_0F0F,
            32'h0000_0000, 5'd0, 5'd31, 5'd16,
            1'b0, 1'b1, 2'b10, 4'b0101, 2'b01, 1'b1, 3'b101, 2'b10,
            3'b000, 3'b100, 1'b1
        );
        start_test("T5_hold_ignores_midcycle_change");
        #2;
        check_expect;
        end_test;

        // T6: t=15 上升沿锁存 V_C
        start_test("T6_capture_next_vector");
        @(posedge clk);
        #1;
        expect_inputs;
        check_expect;
        end_test;

        // T7: t=17 换 V_D 并拉高 flush；未到上升沿前输出仍保持 V_C（flush 同步生效）
        drive_all(
            32'h0000_0000, 32'hFFFF_FFFF, 32'h8000_0001, 32'h7FFF_FFFE,
            32'h0000_0001, 5'd16, 5'd0, 5'd0,
            1'b1, 1'b1, 2'b00, 4'b1000, 2'b10, 1'b1, 3'b001, 2'b00,
            3'b011, 3'b101, 1'b0
        );
        flush = 1'b1;
        start_test("T7_flush_sync_no_comb_effect");
        #1;
        check_expect;
        end_test;

        // T8: t=25 上升沿 flush=1 -> 19 路全部进入气泡态（写使能/分支/跳转/停机清零）
        start_test("T8_flush_inserts_bubble");
        @(posedge clk);
        #1;
        expect_bubble;
        check_expect;
        end_test;

        // T9: flush 保持为 1，即使 t=26 给出全 1 合法输入，t=35 仍是气泡（flush 优先）
        drive_all(
            32'h1234_5678, 32'h1234_567C, 32'hDEAD_BEEF, 32'hCAFE_BABE,
            32'h8000_0FFF, 5'd31, 5'd15, 5'd7,
            1'b1, 1'b1, 2'b11, 4'b1111, 2'b11, 1'b1, 3'b111, 2'b11,
            3'b111, 3'b111, 1'b1
        );
        start_test("T9_flush_priority_over_input");
        @(posedge clk);
        #1;
        expect_bubble;
        check_expect;
        end_test;

        // T10: t=36 撤掉 flush 并给 V_B，t=45 上升沿恢复透传
        flush = 1'b0;
        drive_all(
            32'h0000_1000, 32'h0000_1004, 32'h1111_1111, 32'h2222_2222,
            32'h0000_0333, 5'd1, 5'd2, 5'd3,
            1'b1, 1'b0, 2'b01, 4'b0010, 2'b00, 1'b0, 3'b010, 2'b01,
            3'b101, 3'b011, 1'b0
        );
        start_test("T10_relatch_after_flush");
        @(posedge clk);
        #1;
        expect_inputs;
        check_expect;
        end_test;

        // T11: t=46 时钟高电平中途拉低 rst_n，不等下降沿/上升沿，t=47 立刻回气泡态
        rst_n = 1'b0;
        start_test("T11_async_reset_mid_high");
        #1;
        expect_bubble;
        check_expect;
        end_test;

        // T12: t=55 上升沿时 rst_n 仍为 0 -> 复位优先于时钟，输出保持气泡
        start_test("T12_reset_dominates_posedge");
        @(posedge clk);
        #1;
        expect_bubble;
        check_expect;
        end_test;

        // T13: t=57 复位期间换输入并释放复位，t=58 上升沿前仍不得锁存
        drive_all(
            32'h0000_0000, 32'hFFFF_FFFF, 32'h8000_0001, 32'h7FFF_FFFE,
            32'h0000_0001, 5'd16, 5'd0, 5'd0,
            1'b1, 1'b1, 2'b00, 4'b1000, 2'b10, 1'b1, 3'b001, 2'b00,
            3'b011, 3'b101, 1'b0
        );
        rst_n = 1'b1;
        start_test("T13_release_waits_posedge");
        #1;
        expect_bubble;
        check_expect;
        end_test;

        // T14: t=65 上升沿重新锁存
        start_test("T14_capture_after_release");
        @(posedge clk);
        #1;
        expect_inputs;
        check_expect;
        end_test;

        // T15: 32 拍 walking-1 遍历：5 路 32 位、3 路 5 位、2 位/3 位/4 位控制逐位翻转，
        //      每一拍 19 路输出必须与输入逐位完全一致
        start_test("T15_passthrough_walking_sweep");
        for (i = 0; i < 32; i = i + 1) begin
            case_no = i;
            walk = 32'h0000_0001 << i;
            drive_all(
                walk,
                ~walk,
                walk ^ 32'hA5A5_A5A5,
                (~walk) ^ 32'h5A5A_5A5A,
                (walk << 1) | (walk >> 31),
                i[4:0],
                ~i[4:0],
                i[4:0] ^ 5'b10101,
                i[0],
                i[1],
                i[3:2],
                i[3:0],
                i[5:4],
                i[2],
                i[2:0],
                i[1:0],
                i[2:0],
                i[3:1],
                i[5]
            );
            @(posedge clk);
            #1;
            expect_inputs;
            check_expect;
        end
        case_no = 0;
        end_test;

        // T16: flush 与正常拍交替 8 轮：flush 拍气泡，下一拍正常透传
        start_test("T16_flush_passthrough_alternating");
        for (i = 0; i < 8; i = i + 1) begin
            case_no = i;
            walk = 32'h0000_0001 << (i * 4);
            drive_all(
                walk ^ 32'h1357_9BDF,
                walk ^ 32'h2468_ACE0,
                walk ^ 32'hFFFF_0000,
                walk ^ 32'h0000_FFFF,
                walk ^ 32'h5555_AAAA,
                i[4:0],
                ~i[4:0],
                i[4:0] ^ 5'b11001,
                i[0],
                i[1],
                i[2:1],
                {i[2:0], i[0]},
                i[1:0],
                i[2],
                i[2:0] ^ 3'b110,
                i[1:0],
                i[2:0],
                {i[0], i[2:1]},
                i[1]
            );
            flush = 1'b1;
            @(posedge clk);
            #1;
            expect_bubble;
            check_expect;
            flush = 1'b0;
            @(posedge clk);
            #1;
            expect_inputs;
            check_expect;
        end
        case_no = 0;
        end_test;

        $display("--------------------------------------------------");
        $display("SUMMARY checks=%0d errors=%0d", checks, errors);
        if (errors == 0)
            $display("=== tb_pipe_id_ex PASS: 0 error ===");
        else
            $display("=== tb_pipe_id_ex FAIL: %0d error ===", errors);
        $finish;
    end

endmodule