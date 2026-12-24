//==========================================================
// 文件名  : tb_pipe_hazards.v
// 功能    : 5 级流水线全部 8 类经典冒险专项压测
//           H1 EX->EX 前递 / H2 双前递优先级 / H3 WB->ID 直通 /
//           H4 Store 数据前递 / H5 Load-Use 停顿 / H6 分支冲刷(含投机 sw/ebreak) /
//           H7 RV32M 连续前递 / H8 jalr RAW 前递 + 奇数地址清零
//==========================================================
`timescale 1ns / 1ps

module tb_pipe_hazards;
    reg         clk, rst_n;
    wire [31:0] pc, instr, alu_y, mem_addr, mem_wdata, mem_rdata, halt_pc;
    wire        mem_we, halted, stall_flag, flush_flag;
    integer     errors, cycles, stalls, flushes, idx;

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

    function [31:0] enc_r;
        input [6:0] f7; input [4:0] rs2, rs1; input [2:0] f3; input [4:0] rd;
        enc_r = {f7, rs2, rs1, f3, rd, 7'b0110011};
    endfunction

    function [31:0] enc_i;
        input [11:0] imm; input [4:0] rs1; input [2:0] f3; input [4:0] rd; input [6:0] op;
        enc_i = {imm, rs1, f3, rd, op};
    endfunction

    function [31:0] enc_s;
        input [11:0] imm; input [4:0] rs2, rs1; input [2:0] f3;
        enc_s = {imm[11:5], rs2, rs1, f3, imm[4:0], 7'b0100011};
    endfunction

    function [31:0] enc_b;
        input [12:0] imm; input [4:0] rs2, rs1; input [2:0] f3;
        enc_b = {imm[12], imm[10:5], rs2, rs1, f3, imm[4:1], imm[11], 7'b1100011};
    endfunction

    task chk;
        input [31:0] got, exp;
        input [191:0] tag;
        begin
            if (got !== exp) begin
                $display("FAIL [%0s]: got=0x%08h exp=0x%08h", tag, got, exp);
                errors = errors + 1;
            end else begin
                $display("PASS [%0s]: 0x%08h", tag, got);
            end
        end
    endtask

    initial begin
        errors = 0; idx = 0;
        // H1: EX/MEM->EX & MEM/WB->EX 连续前递
        u_cpu.u_imem.mem[idx] = enc_i(12'd10, 5'd0, 3'b000, 5'd1, 7'b0010011); idx=idx+1; // 0x00: x1 = 10
        u_cpu.u_imem.mem[idx] = enc_i(12'd5,  5'd1, 3'b000, 5'd2, 7'b0010011); idx=idx+1; // 0x04: x2 = x1 + 5 = 15
        u_cpu.u_imem.mem[idx] = enc_r(7'b0000000, 5'd1, 5'd2, 3'b000, 5'd3);   idx=idx+1; // 0x08: x3 = x2 + x1 = 25
        // H2: EX/MEM 优先于 MEM/WB（连续两次写 x4）
        u_cpu.u_imem.mem[idx] = enc_i(12'd1,  5'd0, 3'b000, 5'd4, 7'b0010011); idx=idx+1; // 0x0C: x4 = 1
        u_cpu.u_imem.mem[idx] = enc_i(12'd2,  5'd0, 3'b000, 5'd4, 7'b0010011); idx=idx+1; // 0x10: x4 = 2
        u_cpu.u_imem.mem[idx] = enc_i(12'd10, 5'd4, 3'b000, 5'd5, 7'b0010011); idx=idx+1; // 0x14: x5 = x4 + 10 = 12
        // H3: WB->ID 内部直通（间隔 2 条 nop，第 3 拍读）
        u_cpu.u_imem.mem[idx] = enc_i(12'd7,  5'd0, 3'b000, 5'd6, 7'b0010011); idx=idx+1; // 0x18: x6 = 7
        u_cpu.u_imem.mem[idx] = 32'h0000_0013;                                 idx=idx+1; // 0x1C: nop
        u_cpu.u_imem.mem[idx] = 32'h0000_0013;                                 idx=idx+1; // 0x20: nop
        u_cpu.u_imem.mem[idx] = enc_i(12'd1,  5'd6, 3'b000, 5'd7, 7'b0010011); idx=idx+1; // 0x24: x7 = x6 + 1 = 8
        // H4 + H5: Store 数据前递 + Load-Use 1 拍停顿
        u_cpu.u_imem.mem[idx] = enc_i(12'h05A, 5'd0, 3'b000, 5'd8, 7'b0010011); idx=idx+1; // 0x28: x8 = 0x5A
        u_cpu.u_imem.mem[idx] = enc_s(12'd0,   5'd8, 5'd0, 3'b010);             idx=idx+1; // 0x2C: sw x8, 0(x0) (紧跟前递!)
        u_cpu.u_imem.mem[idx] = enc_i(12'd0,   5'd0, 3'b010, 5'd10, 7'b0000011); idx=idx+1; // 0x30: lw x10, 0(x0)
        u_cpu.u_imem.mem[idx] = enc_i(12'd6,   5'd10, 3'b000, 5'd11, 7'b0010011); idx=idx+1; // 0x34: x11 = x10 + 6 = 0x60 (Load-Use!)
        // H6: 分支命中冲刷，必须掐死紧跟的两条投机指令（sw 与 ebreak）
        u_cpu.u_imem.mem[idx] = enc_b(13'd12, 5'd1, 5'd1, 3'b000);             idx=idx+1; // 0x38: beq x1, x1, +12 -> 0x44
        u_cpu.u_imem.mem[idx] = enc_s(12'd4,  5'd1, 5'd0, 3'b010);             idx=idx+1; // 0x3C: 投机 sw mem[1]=10 (必须被冲刷!)
        u_cpu.u_imem.mem[idx] = 32'h0010_0073;                                 idx=idx+1; // 0x40: 投机 ebreak (必须被冲刷!)
        u_cpu.u_imem.mem[idx] = enc_i(12'd42, 5'd0, 3'b000, 5'd12, 7'b0010011); idx=idx+1; // 0x44: x12 = 42
        // H7: RV32M 连续 RAW 前递（mul -> div）
        u_cpu.u_imem.mem[idx] = enc_r(7'b0000001, 5'd2, 5'd1, 3'b000, 5'd13);  idx=idx+1; // 0x48: x13 = 10 * 15 = 150
        u_cpu.u_imem.mem[idx] = enc_r(7'b0000001, 5'd2, 5'd13, 3'b100, 5'd14); idx=idx+1; // 0x4C: x14 = 150 / 15 = 10
        // H8: jalr 紧跟 RAW 前递 + 奇数目标清零 + PC+4 返回地址立即前递
        u_cpu.u_imem.mem[idx] = enc_i(12'h061, 5'd0, 3'b000, 5'd15, 7'b0010011); idx=idx+1; // 0x50: x15 = 0x61 (奇数)
        u_cpu.u_imem.mem[idx] = enc_i(12'd0,   5'd15, 3'b000, 5'd16, 7'b1100111); idx=idx+1; // 0x54: jalr x16, 0(x15) -> 0x60, x16=0x58
        u_cpu.u_imem.mem[idx] = enc_i(12'd99,  5'd0, 3'b000, 5'd17, 7'b0010011); idx=idx+1; // 0x58: 投机指令(冲刷!)
        u_cpu.u_imem.mem[idx] = enc_i(12'd88,  5'd0, 3'b000, 5'd18, 7'b0010011); idx=idx+1; // 0x5C: 投机指令(冲刷!)
        // 0x60 (idx=24):
        u_cpu.u_imem.mem[idx] = enc_i(12'd4,   5'd16, 3'b000, 5'd19, 7'b0010011); idx=idx+1; // 0x60: x19 = x16 + 4 = 0x5C
        u_cpu.u_imem.mem[idx] = 32'h0010_0073;                                 idx=idx+1; // 0x64: ebreak (真正停机)
        u_cpu.u_imem.mem[idx] = enc_i(12'd77,  5'd0, 3'b000, 5'd20, 7'b0010011); idx=idx+1; // 0x68: 停机后不可执行

        rst_n = 1'b0;
        #22;
        rst_n = 1'b1;

        cycles = 0; stalls = 0; flushes = 0;
        while (cycles < 120 && !halted) begin
            @(posedge clk); #1;
            cycles = cycles + 1;
            if (stall_flag) stalls  = stalls + 1;
            if (flush_flag) flushes = flushes + 1;
        end

        $display("Pipeline finished in %0d cycles (stalls=%0d, flushes=%0d, halt_pc=0x%08h)",
                 cycles, stalls, flushes, halt_pc);

        chk(u_cpu.u_regfile.regs[3],  32'd25,       "H1_ex_mem_fwd");
        chk(u_cpu.u_regfile.regs[5],  32'd12,       "H2_fwd_priority");
        chk(u_cpu.u_regfile.regs[7],  32'd8,        "H3_wb_to_id_bypass");
        chk(u_cpu.u_dmem.mem[0],      32'h0000_005A,"H4_store_rs2_fwd");
        chk(u_cpu.u_regfile.regs[11], 32'h0000_0060,"H5_load_use_stall");
        chk(u_cpu.u_dmem.mem[1],      32'd0,        "H6_squash_spec_sw");
        chk(u_cpu.u_regfile.regs[12], 32'd42,       "H6_branch_target");
        chk(u_cpu.u_regfile.regs[13], 32'd150,      "H7_mul_result");
        chk(u_cpu.u_regfile.regs[14], 32'd10,       "H7_mul_to_div_fwd");
        chk(u_cpu.u_regfile.regs[16], 32'h0000_0058,"H8_jalr_link");
        chk(u_cpu.u_regfile.regs[17], 32'd0,        "H8_squash_1");
        chk(u_cpu.u_regfile.regs[18], 32'd0,        "H8_squash_2");
        chk(u_cpu.u_regfile.regs[19], 32'h0000_005C,"H8_jalr_link_fwd");
        chk(u_cpu.u_regfile.regs[20], 32'd0,        "ebreak_squash_after");
        chk(halt_pc,                  32'h0000_0064,"halt_pc_exact");
        if (stalls < 1 || flushes < 2) begin
            $display("FAIL [hazard_counters]: stalls=%0d flushes=%0d", stalls, flushes);
            errors = errors + 1;
        end

        if (errors == 0)
            $display("=== tb_pipe_hazards PASS: 0 error ===");
        else
            $display("=== tb_pipe_hazards FAIL: %0d error ===", errors);
        $finish;
    end
endmodule
