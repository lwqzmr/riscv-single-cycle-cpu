//==========================================================
// 文件名  : tb_12_ctrl_flow.v
// 位置    : members/12-梁铭皓/（个人验证文件，不放公共 tb/）
// 功能    : 第 12 项「验证 A」自写控制流边界程序的自检查 testbench
//           覆盖 beq 命中/不命中、bne 命中/不命中、jal 链接地址与跳转目标、
//           jal rd=x0 不写链接，并生成 VCD 供波形判读。
// 作者    : 12 · 梁铭皓（AI 辅助生成初稿，按 rtl/ 端口逐项核对）
// 日期    : 2026-12-14
// 跑法    : 在仓库根目录，把本文件放到 members/12-梁铭皓/，
//           iverilog -g2001 -Wall -o tb12.out rtl/*.v members/12-梁铭皓/tb_12_ctrl_flow.v
//           vvp tb12.out
//           或 Vivado：Add Sources 加入 rtl/*.v 与本文件，Set as Top 后 Run Simulation。
// 注意    : 若工具链读不了含中文的 hex 路径，把 12_ctrl_flow.hex 临时复制到仓库根，
//           并把下面的 $readmemh 路径改成 "12_ctrl_flow.hex"。
//==========================================================
`timescale 1ns / 1ps

module tb_12_ctrl_flow;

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

    cpu_top u_cpu (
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
            if (u_cpu.u_regfile.regs[idx] !== exp) begin
                $display("FAIL: x%0d = 0x%08X, exp 0x%08X",
                         idx, u_cpu.u_regfile.regs[idx], exp);
                err_cnt = err_cnt + 1;
            end else begin
                $display("PASS: x%0d = 0x%08X", idx, u_cpu.u_regfile.regs[idx]);
            end
        end
    endtask

    task check_mem;
        input [5:0]  idx;
        input [31:0] exp;
        begin
            if (u_cpu.u_dmem.mem[idx] !== exp) begin
                $display("FAIL: mem[%0d] = 0x%08X, exp 0x%08X",
                         idx, u_cpu.u_dmem.mem[idx], exp);
                err_cnt = err_cnt + 1;
            end else begin
                $display("PASS: mem[%0d] = 0x%08X", idx, u_cpu.u_dmem.mem[idx]);
            end
        end
    endtask

    initial begin
        $dumpfile("tb_12_ctrl_flow.vcd");
        $dumpvars(0, tb_12_ctrl_flow);

        err_cnt = 0;
        rst_n   = 1'b0;

        #1;
        $readmemh("members/12-梁铭皓/12_ctrl_flow.hex", u_cpu.u_imem.mem, 0, 19);
        $display("已加载 members/12-梁铭皓/12_ctrl_flow.hex");

        #99;
        @(negedge clk);
        rst_n = 1'b1;
        $display("---- 开始执行 12_ctrl_flow ----");

        // 14 拍跑完程序，20 拍留余量
        repeat (20) @(negedge clk);

        // 控制流四条路径的终态证据
        check_reg(5'd1,  32'd8);        // bne 命中前把 x1 改成 8
        check_reg(5'd2,  32'd5);
        check_reg(5'd3,  32'd0);        // beq 命中时跳过
        check_reg(5'd4,  32'd7);
        check_reg(5'd5,  32'd1);        // bne 不命中路径
        check_reg(5'd6,  32'd0);        // bne 命中时跳过
        check_reg(5'd7,  32'd2);        // beq 不命中路径
        check_reg(5'd8,  32'h0000_0034);// jal x8 写回 PC+4，不是跳转目标 0x3C
        check_reg(5'd9,  32'd0);        // jal 跳过后未执行
        check_reg(5'd10, 32'd0);        // jal 跳过后未执行
        check_reg(5'd11, 32'd3);        // jal 落点
        check_reg(5'd12, 32'd0);        // jal x0 跳过后未执行
        check_mem(6'd0,  32'd3);

        if (err_cnt == 0)
            $display("=== tb_12_ctrl_flow PASS: 0 error ===");
        else
            $display("=== tb_12_ctrl_flow FAIL: %0d error ===", err_cnt);

        $finish;
    end

    always @(negedge clk) begin
        if (rst_n) begin
            $display("t=%0t pc=0x%08X instr=0x%08X branch_op=%b taken=%b jump=%b alu_y=0x%08X wdata=0x%08X reg_we=%b mem_we=%b",
                     $time, pc, instr, u_cpu.u_decoder.branch_op,
                     u_cpu.branch_taken, u_cpu.jump, alu_y, u_cpu.wdata,
                     u_cpu.u_decoder.reg_we, mem_we);
        end
    end

endmodule
