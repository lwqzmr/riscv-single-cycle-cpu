//==========================================================
// 文件名  : tb_dmem.v
// 模块名  : tb_dmem
// 功能    : dmem 单元测试：组合读、上升沿写、mem_we 判据、addr[7:2]
// 作者    : 员工四（独立全流程）
// 日期    : 2026-12-01
// 预期    : 写完立刻能组合读到；mem_we=0 时写不进去；
//           0x0B 与 0x08 指向同一个字
//==========================================================
`timescale 1ns / 1ps

module tb_dmem;

    reg         clk;
    reg         mem_we;
    reg  [31:0] addr;
    reg  [31:0] wdata;
    wire [31:0] rdata;

    integer err_cnt;

    dmem u_dmem (
        .clk   (clk),
        .mem_we(mem_we),
        .addr  (addr),
        .wdata (wdata),
        .rdata (rdata)
    );

    initial clk = 1'b0;
    always #5 clk = ~clk;

    task check;
        input [127:0] name;
        input [31:0]  got;
        input [31:0]  exp;
        begin
            if (got !== exp) begin
                $display("FAIL: %0s  got=0x%08X  exp=0x%08X", name, got, exp);
                err_cnt = err_cnt + 1;
            end else begin
                $display("PASS: %0s  = 0x%08X", name, got);
            end
        end
    endtask

    initial begin
        err_cnt = 0;
        mem_we  = 1'b0;
        addr    = 32'h0000_0008;
        wdata   = 32'hDEAD_BEEF;

        #1;
        check("初始值", rdata, 32'h0000_0000);

        // mem_we=0：即使有时钟沿也不许写
        @(posedge clk);
        #1;
        check("mem_we=0 不写", rdata, 32'h0000_0000);

        // 正常写：上升沿写入，之后组合读立刻可见
        mem_we = 1'b1;
        @(posedge clk);
        #1;
        check("写入后 rdata", rdata, 32'hDEAD_BEEF);

        mem_we = 1'b0;
        wdata  = 32'h1111_1111;
        @(posedge clk);
        #1;
        check("撤掉 mem_we 后保持", rdata, 32'hDEAD_BEEF);

        // 字节地址 0x0B 与 0x08 是同一个字
        addr = 32'h0000_000B;
        #1;
        check("addr 0x0B 同字", rdata, 32'hDEAD_BEEF);

        // 写另一个字，互不影响
        addr   = 32'h0000_000C;
        wdata  = 32'h0000_0055;
        mem_we = 1'b1;
        @(posedge clk);
        #1;
        mem_we = 1'b0;
        check("addr 0x0C 写入", rdata, 32'h0000_0055);

        addr = 32'h0000_0008;
        #1;
        check("addr 0x08 未被覆盖", rdata, 32'hDEAD_BEEF);

        if (err_cnt == 0)
            $display("=== tb_dmem PASS: 0 error ===");
        else
            $display("=== tb_dmem FAIL: %0d error ===", err_cnt);

        $finish;
    end

endmodule
