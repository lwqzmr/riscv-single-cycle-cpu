//==========================================================
// 文件名  : tb_cpu_w4_jal.v
// 模块名  : tb_cpu_w4_jal
// 功能    : 第 4 周补充验收：jal 的 pc+imm 与 pc+4 两条路径
// 作者    : 员工四（独立全流程）
// 日期    : 2026-12-01
// 判据    : x2=0x08（链接）、x4=4、x6=0（被跳过）
//           mem[2]=0、mem[3]=0（被跳过）、mem[4]=4
//==========================================================
`timescale 1ns / 1ps

module tb_cpu_w4_jal;

    reg clk;
    reg rst_n;

    wire [31:0] pc;
    wire [31:0] instr;
    wire [31:0] alu_y;
    wire        mem_we;
    wire [31:0] mem_addr;
    wire [31:0] mem_wdata;
    wire [31:0] mem_rdata;

    integer err_cnt;

    cpu_top u_cpu_top (
        .clk       (clk),
        .rst_n     (rst_n),
        .pc        (pc),
        .instr     (instr),
        .alu_y     (alu_y),
        .mem_we    (mem_we),
        .mem_addr  (mem_addr),
        .mem_wdata (mem_wdata),
        .mem_rdata (mem_rdata)
    );

    initial clk = 1'b0;
    always #5 clk = ~clk;

    task check_reg;
        input [4:0]  idx;
        input [31:0] exp;
        begin
            if (u_cpu_top.u_regfile.regs[idx] !== exp) begin
                $display("FAIL: x%0d = 0x%08X, exp 0x%08X", idx, u_cpu_top.u_regfile.regs[idx], exp);
                err_cnt = err_cnt + 1;
            end else begin
                $display("PASS: x%0d = 0x%08X", idx, u_cpu_top.u_regfile.regs[idx]);
            end
        end
    endtask

    task check_mem;
        input [5:0]  idx;
        input [31:0] exp;
        begin
            if (u_cpu_top.u_dmem.mem[idx] !== exp) begin
                $display("FAIL: mem[%0d] = 0x%08X, exp 0x%08X", idx, u_cpu_top.u_dmem.mem[idx], exp);
                err_cnt = err_cnt + 1;
            end else begin
                $display("PASS: mem[%0d] = 0x%08X", idx, u_cpu_top.u_dmem.mem[idx]);
            end
        end
    endtask

    initial begin
        $dumpfile("tb_cpu_w4_jal.vcd");
        $dumpvars(0, tb_cpu_w4_jal);

        err_cnt = 0;
        rst_n   = 1'b0;

        #1;
        $readmemh("prog/w4_jal.hex", u_cpu_top.u_imem.mem, 0, 10);
        $display("已加载 prog/w4_jal.hex");

        #99;
        @(negedge clk);
        rst_n = 1'b1;
        $display("---- 开始执行 jal 程序 ----");

        repeat (15) @(negedge clk);

        // 链接地址必须是 pc+4，不是跳转目标
        check_reg(5'd2, 32'h0000_0008);
        check_reg(5'd4, 32'd4);
        check_reg(5'd6, 32'd0);
        check_reg(5'd0, 32'd0);
        check_mem(6'd2, 32'd0);
        check_mem(6'd3, 32'd0);
        check_mem(6'd4, 32'd4);

        if (err_cnt == 0)
            $display("=== tb_cpu_w4_jal PASS: 0 error ===");
        else
            $display("=== tb_cpu_w4_jal FAIL: %0d error ===", err_cnt);

        $finish;
    end

    always @(negedge clk) begin
        if (rst_n) begin
            $display("t=%0t  pc=0x%08X instr=0x%08X alu_y=0x%08X wb_data=%0d mem_we=%b",
                     $time, pc, instr, alu_y, u_cpu_top.wdata, mem_we);
        end
    end

endmodule
