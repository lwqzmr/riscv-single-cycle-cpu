//==========================================================
// 文件名  : tb_pipe_ex_mem.v
// 模块名  : tb_pipe_ex_mem
// 功能    : pipe_ex_mem 自测平台（第三轮作业，04 李智鹏）
// 日期    : 2026-12-24
//
// 测什么（对应第三轮验收要点）：
//   T1  上电异步复位：rst_n=0 且没有任何时钟沿，10 路输出必须全 0
//   T2  复位优先级：复位保持期间遇到 posedge clk 也不允许写入
//   T3  正常锁存：释放复位后第一个上升沿，10 路输出 = 输入
//   T4  无组合穿透：上升沿前改输入，输出仍保持上一拍的值
//   T5  下一上升沿才更新（1 拍延迟）
//   T6  异步复位中间态：时钟高电平中途拉低 rst_n，不等时钟沿立即清零
//   T7  复位后恢复锁存
//   T8  连续 8 拍遍历：mem_op 000~111、wb_sel 00~11、rd 边界 0..28 连续多拍
//   T9  数据通道互不串扰：alu_y / fwd_val / rs2_fwd 三路取不同值并互换
//   T10 拍中改输入输出不变，下一沿才跟上
//   T11 10 路输出在一次比对里全部检查（每拍 chk 里 10 个 if）
//
// 判据：末行 === tb_pipe_ex_mem PASS: 0 error ===
// 看波形：r3_pipe_ex_mem.vcd（本 tb 在根目录生成，*.vcd 已被忽略）
//==========================================================
`timescale 1ns / 1ps

module tb_pipe_ex_mem;

    reg         clk, rst_n;
    reg  [31:0] ex_pc, ex_alu_y, ex_fwd_val, ex_rs2_fwd;
    reg  [4:0]  ex_rd;
    reg         ex_reg_we, ex_mem_we, ex_halt;
    reg  [1:0]  ex_wb_sel;
    reg  [2:0]  ex_mem_op;

    wire [31:0] mem_pc, mem_alu_y, mem_fwd_val, mem_wdata;
    wire [4:0]  mem_rd;
    wire        mem_reg_we, mem_mem_we, mem_halt;
    wire [1:0]  mem_wb_sel;
    wire [2:0]  mem_mem_op;

    integer     errors;
    integer     i;
    reg  [2:0]  ri;

    // 期望值包（drive 时同时写，chk 时逐项比对）
    reg  [31:0] e_pc, e_alu, e_fwd, e_wd;
    reg  [4:0]  e_rd;
    reg         e_rwe, e_mwe, e_halt;
    reg  [1:0]  e_wbs;
    reg  [2:0]  e_mop;

    pipe_ex_mem u_dut (
        .clk         (clk),
        .rst_n       (rst_n),
        .ex_pc       (ex_pc),
        .ex_alu_y    (ex_alu_y),
        .ex_fwd_val  (ex_fwd_val),
        .ex_rs2_fwd  (ex_rs2_fwd),
        .ex_rd       (ex_rd),
        .ex_reg_we   (ex_reg_we),
        .ex_mem_we   (ex_mem_we),
        .ex_wb_sel   (ex_wb_sel),
        .ex_mem_op   (ex_mem_op),
        .ex_halt     (ex_halt),
        .mem_pc      (mem_pc),
        .mem_alu_y   (mem_alu_y),
        .mem_fwd_val (mem_fwd_val),
        .mem_wdata   (mem_wdata),
        .mem_rd      (mem_rd),
        .mem_reg_we  (mem_reg_we),
        .mem_mem_we  (mem_mem_we),
        .mem_wb_sel  (mem_wb_sel),
        .mem_mem_op  (mem_mem_op),
        .mem_halt    (mem_halt)
    );

    initial clk = 1'b0;
    always #5 clk = ~clk;          // 10ns 周期：posedge 在 5,15,25...

    //----------------------------------------------------------
    // 驱动一拍输入，同时把期望值记到 e_*
    //----------------------------------------------------------
    task drive;
        input [31:0] p, ay, fv, r2;
        input [4:0]  rd;
        input        rwe, mwe;
        input [1:0]  wbs;
        input [2:0]  mop;
        input        h;
        begin
            ex_pc      = p;   ex_alu_y   = ay;
            ex_fwd_val = fv;  ex_rs2_fwd = r2;
            ex_rd      = rd;
            ex_reg_we  = rwe; ex_mem_we  = mwe;
            ex_wb_sel  = wbs; ex_mem_op  = mop;
            ex_halt    = h;
            e_pc = p; e_alu = ay; e_fwd = fv; e_wd = r2;
            e_rd = rd; e_rwe = rwe; e_mwe = mwe;
            e_wbs = wbs; e_mop = mop; e_halt = h;
        end
    endtask

    // 期望全 0（复位态）
    task exp_zero;
        begin
            e_pc = 32'd0; e_alu = 32'd0; e_fwd = 32'd0; e_wd = 32'd0;
            e_rd = 5'd0; e_rwe = 1'b0; e_mwe = 1'b0;
            e_wbs = 2'b00; e_mop = 3'b000; e_halt = 1'b0;
        end
    endtask

    //----------------------------------------------------------
    // 10 路输出逐项比对（!== 抓 x/z）
    //----------------------------------------------------------
    task chk;
        input [255:0] tag;
        begin
            if (mem_pc     !== e_pc)   begin errors=errors+1; $display("FAIL [%0s] mem_pc got=0x%08h exp=0x%08h", tag, mem_pc, e_pc); end
            if (mem_alu_y  !== e_alu)  begin errors=errors+1; $display("FAIL [%0s] mem_alu_y got=0x%08h exp=0x%08h", tag, mem_alu_y, e_alu); end
            if (mem_fwd_val!== e_fwd)  begin errors=errors+1; $display("FAIL [%0s] mem_fwd_val got=0x%08h exp=0x%08h", tag, mem_fwd_val, e_fwd); end
            if (mem_wdata  !== e_wd)   begin errors=errors+1; $display("FAIL [%0s] mem_wdata got=0x%08h exp=0x%08h", tag, mem_wdata, e_wd); end
            if (mem_rd     !== e_rd)   begin errors=errors+1; $display("FAIL [%0s] mem_rd got=%0d exp=%0d", tag, mem_rd, e_rd); end
            if (mem_reg_we !== e_rwe)  begin errors=errors+1; $display("FAIL [%0s] mem_reg_we got=%b exp=%b", tag, mem_reg_we, e_rwe); end
            if (mem_mem_we !== e_mwe)  begin errors=errors+1; $display("FAIL [%0s] mem_mem_we got=%b exp=%b", tag, mem_mem_we, e_mwe); end
            if (mem_wb_sel !== e_wbs)  begin errors=errors+1; $display("FAIL [%0s] mem_wb_sel got=%b exp=%b", tag, mem_wb_sel, e_wbs); end
            if (mem_mem_op !== e_mop)  begin errors=errors+1; $display("FAIL [%0s] mem_mem_op got=%b exp=%b", tag, mem_mem_op, e_mop); end
            if (mem_halt   !== e_halt) begin errors=errors+1; $display("FAIL [%0s] mem_halt got=%b exp=%b", tag, mem_halt, e_halt); end
        end
    endtask

    initial begin
        errors = 0;
        $dumpfile("r3_pipe_ex_mem.vcd");
        $dumpvars(0, tb_pipe_ex_mem);

        // ---------------- T1 上电异步复位（无任何时钟沿） ----------------
        rst_n = 1'b0;
        drive(32'hDEAD_BEEF, 32'hFFFF_FFFF, 32'hAAAA_5555, 32'h5555_AAAA,
              5'd31, 1'b1, 1'b1, 2'b11, 3'b111, 1'b1);
        #1;
        exp_zero;
        chk("T1 rst_n=0 无时钟沿 10 路全 0");

        // ---------------- T2 复位期间不允许写入 ----------------
        @(negedge clk);
        drive(32'h1234_5678, 32'h0F0F_0F0F, 32'hF0F0_F0F0, 32'h00FF_00FF,
              5'd17, 1'b1, 1'b1, 2'b10, 3'b101, 1'b1);
        @(posedge clk); #1;
        exp_zero;
        chk("T2 复位期间 posedge 不写入");

        // ---------------- T3 释放复位，第一拍正常锁存 ----------------
        @(negedge clk);
        rst_n = 1'b1;
        drive(32'h0000_0100, 32'h1111_1111, 32'h2222_2222, 32'h3333_3333,
              5'd5, 1'b1, 1'b0, 2'b01, 3'b010, 1'b0);
        @(posedge clk); #1;
        chk("T3 释放复位后首拍锁存");

        // ---------------- T4 沿前改输入，输出不穿透 ----------------
        @(negedge clk);
        drive(32'h0000_0200, 32'h4444_4444, 32'h5555_5555, 32'h6666_6666,
              5'd6, 1'b0, 1'b1, 2'b10, 3'b011, 1'b1);
        e_pc = 32'h0000_0100; e_alu = 32'h1111_1111; e_fwd = 32'h2222_2222; e_wd = 32'h3333_3333;
        e_rd = 5'd5; e_rwe = 1'b1; e_mwe = 1'b0; e_wbs = 2'b01; e_mop = 3'b010; e_halt = 1'b0;
        #1;
        chk("T4 沿前输入已变 输出仍旧值");

        // ---------------- T5 下一上升沿才更新 ----------------
        @(posedge clk); #1;
        drive(32'h0000_0200, 32'h4444_4444, 32'h5555_5555, 32'h6666_6666,
              5'd6, 1'b0, 1'b1, 2'b10, 3'b011, 1'b1);
        // 注意 drive 刚把输入/期望都设成新值，需要回到期望=T4 的旧值前先恢复
        e_pc = 32'h0000_0200; e_alu = 32'h4444_4444; e_fwd = 32'h5555_5555; e_wd = 32'h6666_6666;
        e_rd = 5'd6; e_rwe = 1'b0; e_mwe = 1'b1; e_wbs = 2'b10; e_mop = 3'b011; e_halt = 1'b1;
        chk("T5 下一上升沿更新为新值");

        // ---------------- T6 异步复位中途立即清零 ----------------
        #2; rst_n = 1'b0; #1;
        exp_zero;
        chk("T6 时钟高电平中途拉低 rst_n 立即清零");

        // ---------------- T7 复位恢复后继续锁存 ----------------
        @(negedge clk);
        rst_n = 1'b1;
        drive(32'h0000_0300, 32'h7777_7777, 32'h8888_8888, 32'h9999_9999,
              5'd9, 1'b1, 1'b1, 2'b11, 3'b100, 1'b0);
        @(posedge clk); #1;
        chk("T7 复位恢复后锁存");

        // ---------------- T8 连续 8 拍遍历 mem_op/wb_sel/rd ----------------
        ri = 3'd0;
        for (i = 0; i < 8; i = i + 1) begin
            @(negedge clk);
            ri = i;
            drive(32'h1000_0000 + i * 4,
                  32'h00FF_0000 + i,
                  32'hFFFF_FF00 + i,
                  32'h0000_00AA + i,
                  {ri, 2'b00},
                  ri[0], ~ri[0],
                  ri[1:0], ri[2:0],
                  ri[2]);
            @(posedge clk); #1;
            chk("T8 连续多拍遍历");
        end

        // ---------------- T9 三路数据互不串扰（互换） ----------------
        @(negedge clk);
        drive(32'hAAAA_0001, 32'h1111_1111, 32'h2222_2222, 32'h3333_3333,
              5'd31, 1'b1, 1'b1, 2'b11, 3'b111, 1'b1);
        @(posedge clk); #1;
        chk("T9 alu/fwd/rs2 三路互不串扰(1)");

        @(negedge clk);
        drive(32'hAAAA_0002, 32'h3333_3333, 32'h1111_1111, 32'h2222_2222,
              5'd16, 1'b0, 1'b0, 2'b00, 3'b000, 1'b0);
        @(posedge clk); #1;
        chk("T9 alu/fwd/rs2 三路互不串扰(2)");

        // ---------------- T10 拍中改输入输出不变，下一沿才跟上 ----------------
        @(negedge clk);
        drive(32'hBBBB_0001, 32'hAAAA_AAAA, 32'hBBBB_BBBB, 32'hCCCC_CCCC,
              5'd1, 1'b1, 1'b0, 2'b01, 3'b001, 1'b0);
        @(posedge clk); #1;
        chk("T10 拍初锁存");
        // 拍中（上升沿后 2ns）把输入改成另一组，输出必须不动
        drive(32'hCCCC_0001, 32'hDDDD_DDDD, 32'hEEEE_EEEE, 32'hFFFF_FFFF,
              5'd2, 1'b0, 1'b1, 2'b10, 3'b110, 1'b1);
        #2;
        e_pc = 32'hBBBB_0001; e_alu = 32'hAAAA_AAAA; e_fwd = 32'hBBBB_BBBB; e_wd = 32'hCCCC_CCCC;
        e_rd = 5'd1; e_rwe = 1'b1; e_mwe = 1'b0; e_wbs = 2'b01; e_mop = 3'b001; e_halt = 1'b0;
        chk("T10 拍中改输入 输出不变");
        @(posedge clk); #1;
        drive(32'hCCCC_0001, 32'hDDDD_DDDD, 32'hEEEE_EEEE, 32'hFFFF_FFFF,
              5'd2, 1'b0, 1'b1, 2'b10, 3'b110, 1'b1);
        chk("T10 下一上升沿才跟上");

        // ---------------- 结论 ----------------
        if (errors == 0)
            $display("=== tb_pipe_ex_mem PASS: 0 error ===");
        else
            $display("=== tb_pipe_ex_mem FAIL: %0d error ===", errors);
        $finish;
    end

endmodule
