//==========================================================
// 文件名  : tb_pc.v
// 模块名  : tb_pc
// 功能    : pc 单元测试，覆盖异步复位、上升沿装载与地址边界
// 作者    : 杨佳霖（01）
// 日期    : 2026-12-14
// 说明    : 共 12 个检查用例；所有检查均使用 !==，避免 x 态假通过。
//==========================================================
`timescale 1ns / 1ps

module tb_pc;

    reg         clk;
    reg         rst_n;
    reg  [31:0] pc_next;
    wire [31:0] pc;

    integer err_cnt;
    integer chk_cnt;

    pc u_dut (
        .clk     (clk),
        .rst_n   (rst_n),
        .pc_next (pc_next),
        .pc      (pc)
    );

    initial clk = 1'b0;
    always #5 clk = ~clk;

    // 延迟 1ns 再采样，避开同一仿真时刻内非阻塞赋值的更新竞争。
    task check;
        input [383:0] name;
        input [31:0]  expected;
        begin
            #1;
            chk_cnt = chk_cnt + 1;
            if (pc !== expected) begin
                err_cnt = err_cnt + 1;
                $display("FAIL: %0s  got=0x%08X  expected=0x%08X",
                         name, pc, expected);
            end else begin
                $display("PASS: %0s  pc=0x%08X", name, pc);
            end
        end
    endtask

    initial begin
        err_cnt = 0;
        chk_cnt = 0;
        rst_n = 1'b0;
        pc_next = 32'h0000_0100;

        // 1. 上电后 rst_n 拉低，不等待时钟沿即应清零。
        #2;
        check("初始异步复位", 32'h0000_0000);

        // 2. 复位期间即使出现上升沿，也不得装入非零 pc_next。
        @(posedge clk);
        check("复位跨上升沿保持", 32'h0000_0000);

        // 3. 在下降沿释放复位；没有上升沿时 pc 必须保持为零。
        @(negedge clk);
        rst_n = 1'b1;
        check("释放复位不立即装值", 32'h0000_0000);

        // 4. 释放后的第一个上升沿装入 pc_next。
        @(posedge clk);
        check("上升沿装入 0x100", 32'h0000_0100);

        // 5. 全零地址边界。
        @(negedge clk);
        pc_next = 32'h0000_0000;
        @(posedge clk);
        check("装入全零地址", 32'h0000_0000);

        // 6. 最大字对齐地址边界，检查 32 位均无截断。
        @(negedge clk);
        pc_next = 32'hFFFF_FFFC;
        @(posedge clk);
        check("装入最大字对齐地址", 32'hFFFF_FFFC);

        // 7. 两个上升沿之间改变 pc_next，pc 不应提前跟随。
        pc_next = 32'h1234_5678;
        check("非时钟沿不更新", 32'hFFFF_FFFC);

        // 8. 下一个上升沿才装入刚改变的地址。
        @(posedge clk);
        check("下一上升沿装入新地址", 32'h1234_5678);

        // 9. 在下降沿之后 2ns 中途拉低复位，1ns 后即检查清零。
        @(negedge clk);
        #2;
        rst_n = 1'b0;
        check("中途异步复位即时清零", 32'h0000_0000);

        // 10. 中途复位后继续跨上升沿，输出仍须保持为零。
        @(posedge clk);
        check("中途复位跨上升沿保持", 32'h0000_0000);

        // 11. 在下降沿之后 2ns 释放复位，仍不得提前装入新地址。
        @(negedge clk);
        #2;
        pc_next = 32'h8000_0000;
        rst_n = 1'b1;
        check("中途释放复位不装值", 32'h0000_0000);

        // 12. 释放后的第一个上升沿正常恢复装载。
        @(posedge clk);
        check("释放后恢复装载", 32'h8000_0000);

        $display("--------------------------------------------------");
        $display("共执行 %0d 个检查用例", chk_cnt);
        if (err_cnt == 0) begin
            $display("=== tb_pc PASS: 0 error ===");
        end else begin
            $display("=== tb_pc FAIL: %0d error ===", err_cnt);
        end

        $finish;
    end

endmodule
