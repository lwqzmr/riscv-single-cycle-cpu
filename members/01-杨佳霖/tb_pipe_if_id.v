//==========================================================
// 文件名  : tb_pipe_if_id.v
// 模块名  : tb_pipe_if_id
// 功能    : pipe_if_id 单元测试
//           覆盖异步低有效复位、stall 保持、flush 清 NOP、
//           flush 优先级高于 stall、边界地址全 1 无截断
// 作者    : 杨佳霖（01）
// 日期    : 2026-12-27
// 说明    : 共 20 组状态检查；每组 3 个字段（id_pc / id_pc_plus4 /
//           id_instr）均用 !== 严格比较，避免 x 态假通过。
//==========================================================
`timescale 1ns / 1ps

module tb_pipe_if_id;

    reg         clk;
    reg         rst_n;
    reg         stall;
    reg         flush;
    reg  [31:0] if_pc;
    reg  [31:0] if_pc_plus4;
    reg  [31:0] if_instr;

    wire [31:0] id_pc;
    wire [31:0] id_pc_plus4;
    wire [31:0] id_instr;

    integer err_cnt;
    integer chk_cnt;

    localparam [31:0] NOP = 32'h0000_0013;

    pipe_if_id u_dut (
        .clk         (clk),
        .rst_n       (rst_n),
        .stall       (stall),
        .flush       (flush),
        .if_pc       (if_pc),
        .if_pc_plus4 (if_pc_plus4),
        .if_instr    (if_instr),
        .id_pc       (id_pc),
        .id_pc_plus4 (id_pc_plus4),
        .id_instr    (id_instr)
    );

    initial clk = 1'b0;
    always #5 clk = ~clk;

    // 一组状态检查：三个输出必须同时与期望严格相等
    task check_state;
        input [639:0] name;
        input [31:0]  exp_pc;
        input [31:0]  exp_plus4;
        input [31:0]  exp_instr;
        begin
            chk_cnt = chk_cnt + 1;
            if ((id_pc !== exp_pc) || (id_pc_plus4 !== exp_plus4) ||
                (id_instr !== exp_instr)) begin
                err_cnt = err_cnt + 1;
                $display("FAIL: %0s  id_pc=0x%08X(exp 0x%08X)  id_pc+4=0x%08X(exp 0x%08X)  id_instr=0x%08X(exp 0x%08X)",
                         name, id_pc, exp_pc, id_pc_plus4, exp_plus4, id_instr, exp_instr);
            end else begin
                $display("PASS: %0s  id_pc=0x%08X  id_pc+4=0x%08X  id_instr=0x%08X",
                         name, id_pc, id_pc_plus4, id_instr);
            end
        end
    endtask

    initial begin
        $dumpfile("tb_pipe_if_id.vcd");
        $dumpvars(0, tb_pipe_if_id);

        err_cnt     = 0;
        chk_cnt     = 0;
        rst_n       = 1'b0;
        stall       = 1'b0;
        flush       = 1'b0;
        if_pc       = 32'h0000_0100;
        if_pc_plus4 = 32'h0000_0104;
        if_instr    = 32'hAAAA_5555;

        // T1: 上电异步复位，不等待时钟沿即清零并输出 NOP
        #2;
        check_state("T1_poweron_async_reset", 32'd0, 32'd0, NOP);

        // T2: 复位跨越上升沿，输出仍保持复位值
        @(posedge clk);
        #1;
        check_state("T2_reset_hold_across_posedge", 32'd0, 32'd0, NOP);

        // T3: 在下降沿释放复位，无上升沿时输出不立即更新
        @(negedge clk);
        rst_n       = 1'b1;
        stall       = 1'b0;
        flush       = 1'b0;
        if_pc       = 32'h0000_0040;
        if_pc_plus4 = 32'h0000_0044;
        if_instr    = 32'h00A0_0093;
        #1;
        check_state("T3_release_reset_no_update", 32'd0, 32'd0, NOP);

        // T4: 释放后的第一个上升沿正常装载
        @(posedge clk);
        #1;
        check_state("T4_first_posedge_load", 32'h0000_0040, 32'h0000_0044, 32'h00A0_0093);

        // T5: 两个上升沿之间改变输入，输出不应提前跟随
        @(negedge clk);
        if_pc       = 32'h0000_0080;
        if_pc_plus4 = 32'h0000_0084;
        if_instr    = 32'h1122_3344;
        #1;
        check_state("T5_no_change_between_edges", 32'h0000_0040, 32'h0000_0044, 32'h00A0_0093);

        // T6: 下一个上升沿装入新值，证明连续推进正常
        @(posedge clk);
        #1;
        check_state("T6_continuous_load", 32'h0000_0080, 32'h0000_0084, 32'h1122_3344);

        // T7: stall=1 时在非时钟沿改变输入，输出不得穿透
        @(negedge clk);
        stall       = 1'b1;
        if_pc       = 32'h1234_5678;
        if_pc_plus4 = 32'h1234_567C;
        if_instr    = 32'hDEAD_BEEF;
        #1;
        check_state("T7_stall_no_comb_through", 32'h0000_0080, 32'h0000_0084, 32'h1122_3344);

        // T8: stall=1 跨越上升沿，输出保持不变
        @(posedge clk);
        #1;
        check_state("T8_stall_hold_at_posedge", 32'h0000_0080, 32'h0000_0084, 32'h1122_3344);

        // T9: stall 多拍保持且输入换值，输出仍保持不变
        @(negedge clk);
        if_pc       = 32'hFFFF_FFFC;
        if_pc_plus4 = 32'h0000_0000;
        if_instr    = 32'hFFFF_FFFF;
        @(posedge clk);
        #1;
        check_state("T9_stall_multi_cycle_hold", 32'h0000_0080, 32'h0000_0084, 32'h1122_3344);

        // T10: 释放 stall 后，下一上升沿才装载
        @(negedge clk);
        stall = 1'b0;
        #1;
        check_state("T10a_stall_release_no_update", 32'h0000_0080, 32'h0000_0084, 32'h1122_3344);
        @(posedge clk);
        #1;
        check_state("T10b_stall_release_posedge_load", 32'hFFFF_FFFC, 32'h0000_0000, 32'hFFFF_FFFF);

        // T11: flush=1 强清为 NOP（同时清零 pc / pc_plus4）
        @(negedge clk);
        flush       = 1'b1;
        stall       = 1'b0;
        if_pc       = 32'h0000_0123;
        if_pc_plus4 = 32'h0000_0127;
        if_instr    = 32'hCAFE_BABE;
        @(posedge clk);
        #1;
        check_state("T11_flush_clears_to_NOP", 32'd0, 32'd0, NOP);

        // T12: flush 优先级高于 stall：flush=1 与 stall=1 同拍必须清 NOP
        @(negedge clk);
        flush       = 1'b1;
        stall       = 1'b1;
        if_pc       = 32'h0000_0123;
        if_pc_plus4 = 32'h0000_0127;
        if_instr    = 32'hCAFE_BABE;
        @(posedge clk);
        #1;
        check_state("T12_flush_over_stall", 32'd0, 32'd0, NOP);

        // T13: 释放 flush 但仍 stall=1，必须继续保持 NOP
        @(negedge clk);
        flush = 1'b0;
        stall = 1'b1;
        @(posedge clk);
        #1;
        check_state("T13_after_flush_stall_holds_NOP", 32'd0, 32'd0, NOP);

        // T14: 再释放 stall，下一上升沿恢复正常推进
        @(negedge clk);
        stall       = 1'b0;
        if_pc       = 32'h0000_0200;
        if_pc_plus4 = 32'h0000_0204;
        if_instr    = 32'h0000_0013;
        @(posedge clk);
        #1;
        check_state("T14_unstall_resumes_load", 32'h0000_0200, 32'h0000_0204, NOP);

        // T15: 最大字地址与全 1 指令码边界，确认 32 位均无截断
        @(negedge clk);
        if_pc       = 32'hFFFF_FFFC;
        if_pc_plus4 = 32'h0000_0000;
        if_instr    = 32'hFFFF_FFFF;
        @(posedge clk);
        #1;
        check_state("T15_max_addr_allones_instr", 32'hFFFF_FFFC, 32'h0000_0000, 32'hFFFF_FFFF);

        // T16: 运行中途在非时钟沿拉低 rst_n，异步复位立即生效
        @(negedge clk);
        #2;
        rst_n = 1'b0;
        #1;
        check_state("T16_mid_async_reset_immediate", 32'd0, 32'd0, NOP);

        // T17: 中途复位跨越上升沿仍保持复位值
        @(posedge clk);
        #1;
        check_state("T17_mid_reset_hold_across_posedge", 32'd0, 32'd0, NOP);

        // T18: 中途释放复位，无上升沿时不立即装值
        @(negedge clk);
        rst_n       = 1'b1;
        stall       = 1'b0;
        flush       = 1'b0;
        if_pc       = 32'h0000_0014;
        if_pc_plus4 = 32'h0000_0018;
        if_instr    = 32'h0010_0093;
        #1;
        check_state("T18_mid_release_no_update", 32'd0, 32'd0, NOP);

        // T19: 释放后第一个上升沿恢复装载
        @(posedge clk);
        #1;
        check_state("T19_mid_release_posedge_load", 32'h0000_0014, 32'h0000_0018, 32'h0010_0093);

        $display("--------------------------------------------------");
        $display("Total groups checked: %0d (3 output fields per group)", chk_cnt);
        if (err_cnt == 0)
            $display("=== tb_pipe_if_id PASS: 0 error ===");
        else
            $display("=== tb_pipe_if_id FAIL: %0d error ===", err_cnt);

        $finish;
    end

endmodule
