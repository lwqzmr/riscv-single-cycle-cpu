// tb_r3_10_pipe_fwd.v
// 功能：整机逐拍验证两路 RAW 前递、同名写优先级、WB->ID 直通与 x0 保护。
// 作者：10 冬梓博（AI 辅助）    日期：2026-12-26
`timescale 1ns / 1ps

module tb_r3_10_pipe_fwd;
    localparam [1:0] KEEP = 2'b00, FROM_MEM = 2'b10, FROM_WB = 2'b01;
    localparam [31:0] NOP = 32'h0000_0013;
    localparam ADD = 1'b0, SUB = 1'b1;

    reg clk, rst_n;
    wire [31:0] pc, instr, alu_y, mem_addr, mem_wdata, mem_rdata, halt_pc;
    wire mem_we, halted, stall_flag, flush_flag;
    integer cycle, errors;

    cpu_pipe_top u_cpu (
        .clk        (clk),
        .rst_n      (rst_n),
        .pc         (pc),
        .instr      (instr),
        .alu_y      (alu_y),
        .mem_we     (mem_we),
        .mem_addr   (mem_addr),
        .mem_wdata  (mem_wdata),
        .mem_rdata  (mem_rdata),
        .halted     (halted),
        .halt_pc    (halt_pc),
        .stall_flag (stall_flag),
        .flush_flag (flush_flag)
    );

    initial clk = 1'b0;
    always #5 clk = ~clk;

    initial begin
        $dumpfile("tb_r3_10_pipe_fwd.vcd");
        $dumpvars(0, tb_r3_10_pipe_fwd);
    end

    function [31:0] addi;
        input [4:0] rd, rs1;
        input [11:0] imm;
        addi = {imm, rs1, 3'b000, rd, 7'b0010011};
    endfunction

    function [31:0] rr;
        input is_sub;
        input [4:0] rd, rs1, rs2;
        rr = {1'b0, is_sub, 5'b00000, rs2, rs1, 3'b000, rd, 7'b0110011};
    endfunction

    // 使用四态比较，X/Z 不能被当作通过。所有检查在同一激励进程中顺序执行。
    task check32;
        input [31:0] got, expected;
        input [191:0] name;
        begin
            if (got !== expected) begin
                $display("FAIL C%0d [%0s] got=%08h expected=%08h", cycle, name, got, expected);
                errors = errors + 1;
            end else begin
                // 成功时仅打印下方的逐拍摘要。
            end
        end
    endtask

    // 复位释放后第一个下降沿为 C1。指令按固定拍数检查，不能跳过未命中的 PC。
    task tick;
        begin
            @(negedge clk);
            cycle = cycle + 1;
            check32({29'd0, stall_flag, flush_flag, mem_we}, 32'd0, "stall/redirect/store");
            check32({31'd0, halted}, (cycle == 22) ? 32'd1 : 32'd0, "halted");
        end
    endtask

    task step_ex;
        input [31:0] address;
        input [1:0] sel_a, sel_b;
        input [31:0] a, b, result;
        begin
            tick;
            check32(u_cpu.ex_pc, address, "ex_pc");
            check32({30'd0, u_cpu.fwd_a}, {30'd0, sel_a}, "fwd_a");
            check32({30'd0, u_cpu.fwd_b}, {30'd0, sel_b}, "fwd_b");
            check32(u_cpu.ex_alu_a, a, "ex_alu_a");
            check32(u_cpu.ex_alu_b, b, "ex_alu_b");
            check32(alu_y, result, "alu_y");
            $display("C%0d t=%0d ns EX=%02h fwd_a=%b fwd_b=%b A=%0d B=%0d Y=%0d",
                     cycle, $time, u_cpu.ex_pc[7:0], u_cpu.fwd_a, u_cpu.fwd_b,
                     u_cpu.ex_alu_a, u_cpu.ex_alu_b, alu_y);
        end
    endtask

    initial begin
        rst_n = 1'b0;
        errors = 0;
        cycle = 0;
        #1; // 等 imem 的初始 NOP 填充结束，仅装入程序，不写结果寄存器。

        // 两个种子后连续四条运算，每拍同时用到上一条和上上条指令的结果。
        u_cpu.u_imem.mem[0]  = addi(5'd1, 5'd0, 12'd5);
        u_cpu.u_imem.mem[1]  = addi(5'd2, 5'd1, 12'd3);
        u_cpu.u_imem.mem[2]  = rr(ADD, 5'd3, 5'd2, 5'd1);  //  8 +  5 = 13
        u_cpu.u_imem.mem[3]  = rr(ADD, 5'd4, 5'd2, 5'd3);  //  8 + 13 = 21
        u_cpu.u_imem.mem[4]  = rr(SUB, 5'd5, 5'd4, 5'd3);  // 21 - 13 =  8
        u_cpu.u_imem.mem[5]  = rr(SUB, 5'd6, 5'd4, 5'd5);  // 21 -  8 = 13

        // 同名写，两个读口都必须选最近一次赋给 x7 的 29。
        u_cpu.u_imem.mem[6]  = addi(5'd7, 5'd0, 12'd11);
        u_cpu.u_imem.mem[7]  = addi(5'd7, 5'd0, 12'd29);
        u_cpu.u_imem.mem[8]  = rr(ADD, 5'd8, 5'd7, 5'd7);

        // 相隔两条 NOP，消费者在 ID 时，生产者恰好到 WB。
        u_cpu.u_imem.mem[9]  = addi(5'd9, 5'd0, 12'd37);
        u_cpu.u_imem.mem[10] = NOP;
        u_cpu.u_imem.mem[11] = NOP;
        u_cpu.u_imem.mem[12] = rr(ADD, 5'd10, 5'd9, 5'd9);

        // 让非零结果 63 依次经过 MEM、WB，三条读分别检查 MEM、WB 和 ID 的 x0 保护。
        u_cpu.u_imem.mem[13] = addi(5'd0, 5'd0, 12'd63);
        u_cpu.u_imem.mem[14] = rr(ADD, 5'd11, 5'd0, 5'd0);
        u_cpu.u_imem.mem[15] = rr(ADD, 5'd12, 5'd0, 5'd0);
        u_cpu.u_imem.mem[16] = rr(ADD, 5'd13, 5'd0, 5'd0);
        u_cpu.u_imem.mem[17] = 32'h0010_0073;             // ebreak @ 0x44
        u_cpu.u_imem.mem[18] = addi(5'd14, 5'd0, 12'd99); // 应被冲刷

        #21;
        rst_n = 1'b1;
        tick; // C1 流水线填充
        step_ex(32'h00, KEEP,     KEEP,     32'd0,  32'd5,  32'd5);
        step_ex(32'h04, FROM_MEM, KEEP,     32'd5,  32'd3,  32'd8);
        step_ex(32'h08, FROM_MEM, FROM_WB,  32'd8,  32'd5,  32'd13);
        step_ex(32'h0c, FROM_WB,  FROM_MEM, 32'd8,  32'd13, 32'd21);
        step_ex(32'h10, FROM_MEM, FROM_WB,  32'd21, 32'd13, 32'd8);
        step_ex(32'h14, FROM_WB,  FROM_MEM, 32'd21, 32'd8,  32'd13);

        step_ex(32'h18, KEEP,     KEEP,     32'd0,  32'd11, 32'd11);
        step_ex(32'h1c, KEEP,     KEEP,     32'd0,  32'd29, 32'd29);
        step_ex(32'h20, FROM_MEM, FROM_MEM, 32'd29, 32'd29, 32'd58);
        check32({20'd0, u_cpu.mem_reg_we, u_cpu.mem_rd, u_cpu.wb_reg_we, u_cpu.wb_rd},
                {20'd0, 1'b1, 5'd7, 1'b1, 5'd7}, "two active x7 writers");
        check32(u_cpu.mem_fwd_val, 32'd29, "x7 newer");
        check32(u_cpu.wb_wdata, 32'd11, "x7 older");
        $display("C%0d x7 MEM=%0d WB=%0d", cycle, u_cpu.mem_fwd_val, u_cpu.wb_wdata);

        step_ex(32'h24, KEEP, KEEP, 32'd0,  32'd37, 32'd37);
        step_ex(32'h28, KEEP, KEEP, 32'd0,  32'd0,  32'd0);
        step_ex(32'h2c, KEEP, KEEP, 32'd0,  32'd0,  32'd0);
        check32(u_cpu.id_pc, 32'h30, "consumer in ID");
        check32({16'd0, u_cpu.wb_reg_we, u_cpu.wb_rd, u_cpu.id_rs1, u_cpu.id_rs2},
                {16'd0, 1'b1, 5'd9, 5'd9, 5'd9}, "WB to ID x9 match");
        check32(u_cpu.wb_wdata, 32'd37, "x9 WB");
        check32(u_cpu.rf_rs1_data, 32'd0, "rs1 old");
        check32(u_cpu.rf_rs2_data, 32'd0, "rs2 old");
        check32(u_cpu.id_rs1_data, 32'd37, "rs1 bypass");
        check32(u_cpu.id_rs2_data, 32'd37, "rs2 bypass");
        $display("C%0d x9 WB=%0d RF=%0d/%0d ID=%0d/%0d", cycle, u_cpu.wb_wdata,
                 u_cpu.rf_rs1_data, u_cpu.rf_rs2_data, u_cpu.id_rs1_data, u_cpu.id_rs2_data);
        step_ex(32'h30, KEEP, KEEP, 32'd37, 32'd37, 32'd74);

        step_ex(32'h34, KEEP, KEEP, 32'd0, 32'd63, 32'd63);
        step_ex(32'h38, KEEP, KEEP, 32'd0, 32'd0,  32'd0);
        check32({26'd0, u_cpu.mem_reg_we, u_cpu.mem_rd}, {26'd0, 1'b1, 5'd0}, "MEM targets x0");
        check32(u_cpu.mem_fwd_val, 32'd63, "x0 MEM candidate");
        step_ex(32'h3c, KEEP, KEEP, 32'd0, 32'd0,  32'd0);
        check32({26'd0, u_cpu.wb_reg_we, u_cpu.wb_rd}, {26'd0, 1'b1, 5'd0}, "WB targets x0");
        check32(u_cpu.wb_wdata, 32'd63, "x0 WB candidate");
        check32(u_cpu.id_rs1_data, 32'd0, "x0 ID rs1");
        check32(u_cpu.id_rs2_data, 32'd0, "x0 ID rs2");
        step_ex(32'h40, KEEP, KEEP, 32'd0, 32'd0,  32'd0);
        check32(u_cpu.u_regfile.regs[0], 32'd0, "x0 after WB");

        tick;
        check32(u_cpu.ex_pc, 32'h44, "ebreak EX");
        check32({31'd0, u_cpu.ex_halt}, 32'd1, "ex_halt");
        repeat (3) tick; // 固定上界，停机失效也会结束并报错。
        check32(halt_pc, 32'h44, "halt_pc");
        check32(u_cpu.u_regfile.regs[0],  32'd0,  "x0");
        check32(u_cpu.u_regfile.regs[1],  32'd5,  "x1");
        check32(u_cpu.u_regfile.regs[2],  32'd8,  "x2");
        check32(u_cpu.u_regfile.regs[3],  32'd13, "x3");
        check32(u_cpu.u_regfile.regs[4],  32'd21, "x4");
        check32(u_cpu.u_regfile.regs[5],  32'd8,  "x5");
        check32(u_cpu.u_regfile.regs[6],  32'd13, "x6");
        check32(u_cpu.u_regfile.regs[7],  32'd29, "x7");
        check32(u_cpu.u_regfile.regs[8],  32'd58, "x8");
        check32(u_cpu.u_regfile.regs[9],  32'd37, "x9");
        check32(u_cpu.u_regfile.regs[10], 32'd74, "x10");
        check32(u_cpu.u_regfile.regs[11], 32'd0,  "x11");
        check32(u_cpu.u_regfile.regs[12], 32'd0,  "x12");
        check32(u_cpu.u_regfile.regs[13], 32'd0,  "x13");
        check32(u_cpu.u_regfile.regs[14], 32'd0,  "post-ebreak x14");
        $display("C%0d halted=%b halt_pc=%08h x0=%0d x8=%0d x10=%0d", cycle, halted, halt_pc,
                 u_cpu.u_regfile.regs[0], u_cpu.u_regfile.regs[8], u_cpu.u_regfile.regs[10]);
        if (errors == 0)
            $display("=== tb_r3_10_pipe_fwd PASS: 0 error ===");
        else
            $display("=== tb_r3_10_pipe_fwd FAIL: %0d error ===", errors);
        $finish;
    end
endmodule
