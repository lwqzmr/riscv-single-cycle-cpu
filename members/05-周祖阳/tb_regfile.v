// tb_regfile.v  —  regfile 单元级测试平台（05 周祖阳）
//
// 覆盖 6 个用例：
//   T1 x0 上电读出为 0（两读口）
//   T2 正常写入后能读回
//   T3 reg_we = 0 时不写入
//   T4 向 x0 写入被拦截（写入侧保护）
//   T5 两个读口同时读不同寄存器，互不干扰
//   T6 同一寄存器被再次写入时，新值覆盖旧值
//
// 期望输出：=== tb_regfile PASS: 0 error ===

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

    reg  [31:0] expected;
    integer     errors;
    integer     checks;

    // DUT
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

    // 10 ns 周期
    initial clk = 1'b0;
    always #5 clk = ~clk;

    // 检查任务：读数与期望值比较
    task check;
        input [255:0] name;
        input [31:0]  actual;
        input [31:0]  want;
        begin
            checks = checks + 1;
            if (actual === want) begin
                $display("PASS: %0s  = 0x%08h", name, actual);
            end else begin
                errors = errors + 1;
                $display("FAIL: %0s  got 0x%08h, want 0x%08h", name, actual, want);
            end
        end
    endtask

    // 写一个寄存器：保持写使能一个上升沿
    task write_reg;
        input [4:0]  idx;
        input [31:0] val;
        begin
            @(negedge clk);
            reg_we = 1'b1;
            rd     = idx;
            wdata  = val;
            @(negedge clk);
            reg_we = 1'b0;
        end
    endtask

    initial begin
        errors = 0;
        checks = 0;
        reg_we = 1'b0;
        rd     = 5'd0;
        wdata  = 32'd0;
        rs1    = 5'd0;
        rs2    = 5'd0;

        // ---------------- T1 x0 上电为 0 ----------------
        #2;
        rs1 = 5'd0; rs2 = 5'd0;
        #1;
        check("T1 x0 read port1", rs1_data, 32'h00000000);
        check("T1 x0 read port2", rs2_data, 32'h00000000);

        // ---------------- T2 正常写入后读回 ----------------
        write_reg(5'd5, 32'h00001234);
        rs1 = 5'd5; rs2 = 5'd5;
        #1;
        check("T2 x5 write/read", rs1_data, 32'h00001234);

        // ---------------- T3 reg_we = 0 不写入 ----------------
        @(negedge clk);
        reg_we = 1'b0;
        rd     = 5'd6;
        wdata  = 32'hFFFFFFFF;
        @(negedge clk);
        rs1 = 5'd6;
        #1;
        check("T3 reg_we=0 no write", rs1_data, 32'h00000000);

        // ---------------- T4 写 x0 被拦截 ----------------
        write_reg(5'd0, 32'hDEADBEEF);
        rs1 = 5'd0; rs2 = 5'd0;
        #1;
        check("T4 x0 write blocked p1", rs1_data, 32'h00000000);
        check("T4 x0 write blocked p2", rs2_data, 32'h00000000);

        // ---------------- T5 两读口独立 ----------------
        write_reg(5'd7, 32'hA5A55A5A);
        write_reg(5'd9, 32'h5A5AA5A5);
        rs1 = 5'd7; rs2 = 5'd9;
        #1;
        check("T5 port1 rs1=x7", rs1_data, 32'hA5A55A5A);
        check("T5 port2 rs2=x9", rs2_data, 32'h5A5AA5A5);
        // 交换读口，确认互不串扰
        rs1 = 5'd9; rs2 = 5'd7;
        #1;
        check("T5 port1 rs1=x9", rs1_data, 32'h5A5AA5A5);
        check("T5 port2 rs2=x7", rs2_data, 32'hA5A55A5A);

        // ---------------- T6 重复写入覆盖旧值 ----------------
        write_reg(5'd5, 32'hCAFEF00D);
        rs1 = 5'd5;
        #1;
        check("T6 x5 overwrite", rs1_data, 32'hCAFEF00D);

        // ---------------- 汇总 ----------------
        #2;
        if (errors == 0) begin
            $display("=== tb_regfile PASS: 0 error ===");
        end else begin
            $display("=== tb_regfile FAIL: %0d error ===", errors);
        end
        $display("checks = %0d", checks);
        $finish;
    end

endmodule