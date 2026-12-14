//==========================================================
// 文件名  : tb_dmem.v
// 模块名  : tb_dmem
// 功能    : dmem 单元测试：组合读、时序写、写使能、字对齐、边界
// 作者    : 常博涵（08 号）
// 整理    : 冉心定（集成）2026-12-14 —— 修正 T1 判据与边界地址，见 说明.md
// 用法    : iverilog -g2001 -o out.vvp members/08-常博涵/dmem.v \
//                         members/08-常博涵/tb_dmem.v
//           vvp out.vvp
//==========================================================
`timescale 1ns / 1ps

module tb_dmem ();

    reg         clk;
    reg         mem_we;
    reg  [31:0] addr;
    reg  [31:0] wdata;
    wire [31:0] rdata;

    integer error_cnt;

    dmem u_dmem (
        .clk   (clk),
        .mem_we(mem_we),
        .addr  (addr),
        .wdata (wdata),
        .rdata (rdata)
    );

    initial clk = 1'b0;
    always #5 clk = ~clk;

    initial begin
        mem_we    = 1'b0;
        addr      = 32'd0;
        wdata     = 32'd0;
        error_cnt = 0;
        #10;

        // T1：没写过的单元必须是 0，不是 X
        //     原版这里断言 === 32'hxxxxxxxx，把"未初始化"当成了正确行为
        addr = 32'h0000_0000; mem_we = 1'b0; #10;
        if (rdata !== 32'h0000_0000) begin
            $display("FAIL: T1 uninitialized = 0x%08x, exp 0x00000000", rdata);
            error_cnt = error_cnt + 1;
        end else begin
            $display("PASS: T1 uninitialized = 0");
        end

        // T2：写 addr 0 再读回
        addr = 32'h0000_0000; wdata = 32'h1234_5678; mem_we = 1'b1;
        #10; mem_we = 1'b0;
        if (rdata !== 32'h1234_5678) begin
            $display("FAIL: T2 write/read addr0 = 0x%08x", rdata);
            error_cnt = error_cnt + 1;
        end else begin
            $display("PASS: T2 write/read addr0");
        end

        // T3：上边界——64 字 = 256 B，最后一个字是 0xFC（字下标 63）
        //     原版这里用 0x0FFC（字下标 1023），那是 1024 字的边界
        addr = 32'h0000_00FC; wdata = 32'hDEAD_BEEF; mem_we = 1'b1;
        #10; mem_we = 1'b0;
        if (rdata !== 32'hDEAD_BEEF) begin
            $display("FAIL: T3 boundary addr 0xFC = 0x%08x", rdata);
            error_cnt = error_cnt + 1;
        end else begin
            $display("PASS: T3 boundary addr 0xFC");
        end

        // T4：同一地址连续写两次，读到的是后一次
        addr = 32'h0000_0004; wdata = 32'h1111_1111; mem_we = 1'b1; #10;
        addr = 32'h0000_0004; wdata = 32'h2222_2222; mem_we = 1'b1; #10;
        mem_we = 1'b0;
        if (rdata !== 32'h2222_2222) begin
            $display("FAIL: T4 same-addr overwrite = 0x%08x", rdata);
            error_cnt = error_cnt + 1;
        end else begin
            $display("PASS: T4 same-addr overwrite");
        end

        // T5：写 addr 8
        addr = 32'h0000_0008; wdata = 32'h3333_3333; mem_we = 1'b1; #10;
        mem_we = 1'b0;
        if (rdata !== 32'h3333_3333) begin
            $display("FAIL: T5 write addr8 = 0x%08x", rdata);
            error_cnt = error_cnt + 1;
        end else begin
            $display("PASS: T5 write addr8");
        end

        // T6：邻字不串——读 addr 4 应仍是 T4 写的值，不是 T5 的
        addr = 32'h0000_0004; #5;
        if (rdata !== 32'h2222_2222) begin
            $display("FAIL: T6 neighbor intact = 0x%08x, exp 0x22222222", rdata);
            error_cnt = error_cnt + 1;
        end else begin
            $display("PASS: T6 neighbor intact");
        end

        // T7：写使能为 0 时不写
        addr = 32'h0000_0008; wdata = 32'hAAAA_AAAA; mem_we = 1'b0; #10;
        if (rdata !== 32'h3333_3333) begin
            $display("FAIL: T7 mem_we=0 must not write = 0x%08x", rdata);
            error_cnt = error_cnt + 1;
        end else begin
            $display("PASS: T7 mem_we=0 must not write");
        end

        $display("--------------------------------------------------");
        if (error_cnt == 0)
            $display("=== tb_dmem PASS: 0 error ===");
        else
            $display("=== tb_dmem FAIL: %0d error ===", error_cnt);

        $finish;
    end

endmodule
