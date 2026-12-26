//==========================================================
// 文件名  : tb_pipe_mem_wb.v
// 功能    : pipe_mem_wb（MEM/WB 段寄存器）自检测试台（05 周祖阳 第三轮）
// 检查方式: 每项输出用 !== 全比对（x/z 也会被抓出来）
// 用例    : T1 上电异步复位（无时钟沿）/ T2 复位优先于时钟沿 /
//           T3 释放复位后未到沿不跟随 / T4 第一个上升沿锁存 /
//           T5 拍中改输入输出保持不变（无组合穿透）/ T6 下一个沿才更新（1 拍延迟）/
//           T7 时钟高电平中途异步复位立即清零 / T8 复位跨过上升沿仍为 0 /
//           T9 复位释放后重新锁存 / T10~T11 连续 10 拍遍历
//           （wb_sel 00~11、rd=0/1/4..28/31、三路数据互不串扰、边界值全覆盖）
//==========================================================
`timescale 1ns / 1ps

module tb_pipe_mem_wb;

    reg         clk;
    reg         rst_n;
    reg  [31:0] mem_pc;
    reg  [31:0] mem_fwd_val;
    reg  [31:0] mem_rdata;
    reg  [4:0]  mem_rd;
    reg         mem_reg_we;
    reg  [1:0]  mem_wb_sel;
    reg         mem_halt;

    wire [31:0] wb_pc;
    wire [31:0] wb_fwd_val;
    wire [31:0] wb_mem_rdata;
    wire [4:0]  wb_rd;
    wire        wb_reg_we;
    wire [1:0]  wb_wb_sel;
    wire        wb_halt;

    integer errors;
    integer checks;
    integer i;
    integer k;

    // 上一拍期望值（用于 T10：拍中改输入后输出必须还等于它）
    reg  [31:0] exp_pc;
    reg  [31:0] exp_fwd;
    reg  [31:0] exp_rdata;
    reg  [4:0]  exp_rd;
    reg         exp_we;
    reg  [1:0]  exp_sel;
    reg         exp_halt;

    // 连续 10 拍遍历向量
    reg  [31:0] v_pc  [0:9];
    reg  [31:0] v_fwd [0:9];
    reg  [31:0] v_rdt [0:9];
    reg  [4:0]  v_rd  [0:9];
    reg         v_we  [0:9];
    reg  [1:0]  v_sel [0:9];
    reg         v_halt[0:9];

    pipe_mem_wb u_dut (
        .clk          (clk),
        .rst_n        (rst_n),
        .mem_pc       (mem_pc),
        .mem_fwd_val  (mem_fwd_val),
        .mem_rdata    (mem_rdata),
        .mem_rd       (mem_rd),
        .mem_reg_we   (mem_reg_we),
        .mem_wb_sel   (mem_wb_sel),
        .mem_halt     (mem_halt),
        .wb_pc        (wb_pc),
        .wb_fwd_val   (wb_fwd_val),
        .wb_mem_rdata (wb_mem_rdata),
        .wb_rd        (wb_rd),
        .wb_reg_we    (wb_reg_we),
        .wb_wb_sel    (wb_wb_sel),
        .wb_halt      (wb_halt)
    );

    initial clk = 1'b0;
    always #5 clk = ~clk;   // 周期 10 ns：上升沿 5/15/25/35/45...，下降沿 10/20/30/40...

    // 7 路输出一次性比对：逐项计 checks，任一不符 errors+1
    task expect_all;
        input [8*32-1:0] tag;
        input [31:0] e_pc;
        input [31:0] e_fwd;
        input [31:0] e_rdata;
        input [4:0]  e_rd;
        input        e_we;
        input [1:0]  e_sel;
        input        e_halt;
        reg          ok;
        begin
            ok = 1'b1;

            checks = checks + 1;
            if (wb_pc !== e_pc) begin
                ok = 1'b0; errors = errors + 1;
                $display("FAIL [%0s] wb_pc        got=0x%08h exp=0x%08h", tag, wb_pc, e_pc);
            end

            checks = checks + 1;
            if (wb_fwd_val !== e_fwd) begin
                ok = 1'b0; errors = errors + 1;
                $display("FAIL [%0s] wb_fwd_val   got=0x%08h exp=0x%08h", tag, wb_fwd_val, e_fwd);
            end

            checks = checks + 1;
            if (wb_mem_rdata !== e_rdata) begin
                ok = 1'b0; errors = errors + 1;
                $display("FAIL [%0s] wb_mem_rdata got=0x%08h exp=0x%08h", tag, wb_mem_rdata, e_rdata);
            end

            checks = checks + 1;
            if (wb_rd !== e_rd) begin
                ok = 1'b0; errors = errors + 1;
                $display("FAIL [%0s] wb_rd        got=%0d exp=%0d", tag, wb_rd, e_rd);
            end

            checks = checks + 1;
            if (wb_reg_we !== e_we) begin
                ok = 1'b0; errors = errors + 1;
                $display("FAIL [%0s] wb_reg_we    got=%0b exp=%0b", tag, wb_reg_we, e_we);
            end

            checks = checks + 1;
            if (wb_wb_sel !== e_sel) begin
                ok = 1'b0; errors = errors + 1;
                $display("FAIL [%0s] wb_wb_sel    got=%0d exp=%0d", tag, wb_wb_sel, e_sel);
            end

            checks = checks + 1;
            if (wb_halt !== e_halt) begin
                ok = 1'b0; errors = errors + 1;
                $display("FAIL [%0s] wb_halt      got=%0b exp=%0b", tag, wb_halt, e_halt);
            end

            if (ok)
                $display("PASS [%0s] pc=%08h fwd=%08h rdata=%08h rd=%0d we=%0b sel=%0d halt=%0b",
                         tag, wb_pc, wb_fwd_val, wb_mem_rdata, wb_rd, wb_reg_we, wb_wb_sel, wb_halt);
        end
    endtask

    // 把当前输入记成"上一拍期望值"
    task snapshot_expect;
        begin
            exp_pc    = mem_pc;
            exp_fwd   = mem_fwd_val;
            exp_rdata = mem_rdata;
            exp_rd    = mem_rd;
            exp_we    = mem_reg_we;
            exp_sel   = mem_wb_sel;
            exp_halt  = mem_halt;
        end
    endtask

    initial begin
        errors = 0;
        checks = 0;

        $dumpfile("r3_pipe_mem_wb.vcd");
        $dumpvars(0, tb_pipe_mem_wb);

        // 遍历向量：wb_sel 00~11 全组合；rd 覆盖 0/1/4..28/31；
        // 三路数据用可区分的特殊值（全 1、0xAAAA5555/0x5555AAAA、0x80000000、0...）
        v_pc[0]=32'hFFFF_FFFF; v_fwd[0]=32'hAAAA_5555; v_rdt[0]=32'h5555_AAAA; v_rd[0]=5'd0;  v_we[0]=1'b0; v_sel[0]=2'b00; v_halt[0]=1'b0;
        v_pc[1]=32'hAAAA_5555; v_fwd[1]=32'h5555_AAAA; v_rdt[1]=32'hAAAA_5555; v_rd[1]=5'd4;  v_we[1]=1'b1; v_sel[1]=2'b01; v_halt[1]=1'b1;
        v_pc[2]=32'h5555_AAAA; v_fwd[2]=32'h8000_0000; v_rdt[2]=32'hFFFF_FFFF; v_rd[2]=5'd8;  v_we[2]=1'b0; v_sel[2]=2'b10; v_halt[2]=1'b0;
        v_pc[3]=32'h8000_0000; v_fwd[3]=32'h0000_0000; v_rdt[3]=32'h0000_0000; v_rd[3]=5'd12; v_we[3]=1'b1; v_sel[3]=2'b11; v_halt[3]=1'b1;
        v_pc[4]=32'h0000_0000; v_fwd[4]=32'hFFFF_FFFF; v_rdt[4]=32'h8000_0000; v_rd[4]=5'd16; v_we[4]=1'b1; v_sel[4]=2'b00; v_halt[4]=1'b0;
        v_pc[5]=32'h0000_0001; v_fwd[5]=32'h1234_5678; v_rdt[5]=32'h9ABC_DEF0; v_rd[5]=5'd20; v_we[5]=1'b0; v_sel[5]=2'b01; v_halt[5]=1'b1;
        v_pc[6]=32'h7FFF_FFFE; v_fwd[6]=32'hDEAD_BEEF; v_rdt[6]=32'hCAFE_F00D; v_rd[6]=5'd24; v_we[6]=1'b1; v_sel[6]=2'b10; v_halt[6]=1'b0;
        v_pc[7]=32'h1234_5678; v_fwd[7]=32'hFEDC_BA98; v_rdt[7]=32'h7654_3210; v_rd[7]=5'd28; v_we[7]=1'b1; v_sel[7]=2'b11; v_halt[7]=1'b0;
        v_pc[8]=32'hFFFF_FFFC; v_fwd[8]=32'hF0F0_F0F0; v_rdt[8]=32'h0F0F_0F0F; v_rd[8]=5'd31; v_we[8]=1'b1; v_sel[8]=2'b01; v_halt[8]=1'b1;
        v_pc[9]=32'h0000_0004; v_fwd[9]=32'h0000_0001; v_rdt[9]=32'h8000_0000; v_rd[9]=5'd1;  v_we[9]=1'b0; v_sel[9]=2'b11; v_halt[9]=1'b0;

        // 初始：复位未拉低，输入给一组非零值 V1
        rst_n       = 1'b1;
        mem_pc      = 32'hDEAD_BEEF;
        mem_fwd_val = 32'h1357_2468;
        mem_rdata   = 32'h89AB_CDEF;
        mem_rd      = 5'd7;
        mem_reg_we  = 1'b1;
        mem_wb_sel  = 2'b01;
        mem_halt    = 1'b1;

        #1;                   // t=1：拉低复位（negedge 触发）
        rst_n = 1'b0;
        #1;                   // t=2：还没到第一个上升沿（t=5）
        expect_all("T1_async_reset_no_clk", 32'd0, 32'd0, 32'd0, 5'd0, 1'b0, 2'b00, 1'b0);

        #6;                   // t=8：越过 t=5 的上升沿，但 rst_n 仍为 0
        expect_all("T2_reset_dominate_clk", 32'd0, 32'd0, 32'd0, 5'd0, 1'b0, 2'b00, 1'b0);

        #1;                   // t=9：释放复位
        rst_n = 1'b1;
        #2;                   // t=11：释放后、下一个上升沿（t=15）之前
        expect_all("T3_after_release_before_edge", 32'd0, 32'd0, 32'd0, 5'd0, 1'b0, 2'b00, 1'b0);

        #5;                   // t=16：t=15 上升沿锁存 V1
        expect_all("T4_capture_v1_at_posedge", 32'hDEAD_BEEF, 32'h1357_2468, 32'h89AB_CDEF, 5'd7, 1'b1, 2'b01, 1'b1);

        // t=16：拍中改输入 V2
        mem_pc      = 32'h1111_2222;
        mem_fwd_val = 32'h3333_4444;
        mem_rdata   = 32'h5555_6666;
        mem_rd      = 5'd31;
        mem_reg_we  = 1'b0;
        mem_wb_sel  = 2'b10;
        mem_halt    = 1'b0;
        #2;                   // t=18：仍在下一次上升沿（t=25）之前
        expect_all("T5_hold_on_midcycle_change", 32'hDEAD_BEEF, 32'h1357_2468, 32'h89AB_CDEF, 5'd7, 1'b1, 2'b01, 1'b1);

        #8;                   // t=26：t=25 上升沿锁存 V2
        expect_all("T6_capture_v2_one_cycle", 32'h1111_2222, 32'h3333_4444, 32'h5555_6666, 5'd31, 1'b0, 2'b10, 1'b0);

        // t=26：时钟处于高电平（25~30 ns），先改输入 V3，再在拍中拉低复位
        mem_pc      = 32'hAAAA_BBBB;
        mem_fwd_val = 32'hCCCC_DDDD;
        mem_rdata   = 32'hEEEE_FFFF;
        mem_rd      = 5'd16;
        mem_reg_we  = 1'b1;
        mem_wb_sel  = 2'b11;
        mem_halt    = 1'b1;
        #1;                   // t=27
        rst_n = 1'b0;         // 时钟高电平中途异步复位
        #1;                   // t=28：不等时钟沿，立即清零
        expect_all("T7_async_reset_midcycle", 32'd0, 32'd0, 32'd0, 5'd0, 1'b0, 2'b00, 1'b0);

        #7;                   // t=35：期间 t=35 上升沿，rst_n=0
        #1;                   // t=36
        expect_all("T8_reset_over_posedge", 32'd0, 32'd0, 32'd0, 5'd0, 1'b0, 2'b00, 1'b0);

        rst_n = 1'b1;         // t=36：释放复位，输入仍是 V3
        #9;                   // t=45：上升沿锁存 V3
        #1;                   // t=46
        expect_all("T9_relatch_after_reset", 32'hAAAA_BBBB, 32'hCCCC_DDDD, 32'hEEEE_FFFF, 5'd16, 1'b1, 2'b11, 1'b1);

        snapshot_expect;      // 上一拍期望 = V3

        // 连续 10 拍遍历：每个下降沿换一组输入，拍中确认输出不变，上升沿后确认更新
        for (i = 0; i < 10; i = i + 1) begin
            @(negedge clk);
            mem_pc      = v_pc[i];
            mem_fwd_val = v_fwd[i];
            mem_rdata   = v_rdt[i];
            mem_rd      = v_rd[i];
            mem_reg_we  = v_we[i];
            mem_wb_sel  = v_sel[i];
            mem_halt    = v_halt[i];
            #1;
            expect_all("T10_hold_before_edge", exp_pc, exp_fwd, exp_rdata, exp_rd, exp_we, exp_sel, exp_halt);

            @(posedge clk);
            #1;
            snapshot_expect;
            expect_all("T11_capture_sweep", exp_pc, exp_fwd, exp_rdata, exp_rd, exp_we, exp_sel, exp_halt);
        end

        #1;
        if (errors == 0)
            $display("=== tb_pipe_mem_wb PASS: 0 error ===");
        else
            $display("=== tb_pipe_mem_wb FAIL: %0d error ===", errors);
        $display("checks = %0d", checks);
        $finish;
    end

endmodule