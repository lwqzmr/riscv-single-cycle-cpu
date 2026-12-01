//==========================================================
// 文件名  : tb_regfile.v
// 模块名  : tb_regfile
// 功能    : regfile 单元测试：写后读、x0 双保护、写使能
// 作者    : 员工四（独立全流程）
// 日期    : 2026-12-01
// 预期    : x5 写入 0x1234 后可读出；写 x0 无效；reg_we=0 无效
//==========================================================
`timescale 1ns / 1ps

module tb_regfile;

    reg         clk;
    reg         reg_we;
    reg  [4:0]  rs1;
    reg  [4:0]  rs2;
    reg  [4:0]  rd;
    reg  [31:0] wdata;
    wire [31:0] rs1_data;
    wire [31:0] rs2_data;

    integer err_cnt;

    regfile u_regfile (
        .clk      (clk),
        .reg_we   (reg_we),
        .rs1      (rs1),
        .rs2      (rs2),
        .rd       (rd),
        .wdata    (wdata),
        .rs1_data (rs1_data),
        .rs2_data (rs2_data)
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
        reg_we  = 1'b0;
        rs1     = 5'd0;
        rs2     = 5'd0;
        rd      = 5'd0;
        wdata   = 32'd0;

        #1;
        check("x0 初始为 0", rs1_data, 32'h0000_0000);

        // 正常写 x5，下一拍组合读出
        reg_we = 1'b1;
        rd     = 5'd5;
        wdata  = 32'h0000_1234;
        @(posedge clk);
        #1;
        reg_we = 1'b0;
        rs1    = 5'd5;
        #1;
        check("x5 写后读", rs1_data, 32'h0000_1234);

        // reg_we=0 时不许写
        rd    = 5'd6;
        wdata = 32'h0000_5678;
        @(posedge clk);
        #1;
        rs1 = 5'd6;
        #1;
        check("reg_we=0 不写", rs1_data, 32'h0000_0000);

        // 写 x0 必须被丢弃
        reg_we = 1'b1;
        rd     = 5'd0;
        wdata  = 32'hFFFF_FFFF;
        @(posedge clk);
        #1;
        reg_we = 1'b0;
        rs1    = 5'd0;
        rs2    = 5'd0;
        #1;
        check("写 x0 后读 x0", rs1_data, 32'h0000_0000);
        check("x0 第二读口", rs2_data, 32'h0000_0000);

        // 两路读口独立
        reg_we = 1'b1;
        rd     = 5'd7;
        wdata  = 32'hA5A5_5A5A;
        @(posedge clk);
        #1;
        reg_we = 1'b0;
        rs1    = 5'd7;
        rs2    = 5'd5;
        #1;
        check("rs1 = x7", rs1_data, 32'hA5A5_5A5A);
        check("rs2 = x5", rs2_data, 32'h0000_1234);

        if (err_cnt == 0)
            $display("=== tb_regfile PASS: 0 error ===");
        else
            $display("=== tb_regfile FAIL: %0d error ===", err_cnt);

        $finish;
    end

endmodule
