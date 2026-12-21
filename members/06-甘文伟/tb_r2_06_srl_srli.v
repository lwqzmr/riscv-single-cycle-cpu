//==========================================================
// 文件名  : tb_r2_06_srl_srli.v
// 模块名  : tb_r2_06_srl_srli
// 功能    : 第二轮整机端到端自检：srl / srli（逻辑右移 R/I 型）
// 作者    : 06 甘文伟
// 日期    : 2026-12-21
// 接口版本: v2.0（docs/interface.md §2.9）
// 说明    : 覆盖最高位为 1 的负数逻辑右移补 0（与 sra/srai 对照）、
//           移位量 0 与 31 极值、srl 移位量 >= 32 仅取低 5 位、
//           普通正数逻辑右移、x0 写保护、非法 funct7 防护、
//           以及 srli/srl 执行拍的 decoder 控制信号与数据通路核对。
//==========================================================
`timescale 1ns / 1ps

module tb_r2_06_srl_srli;

    reg         clk;
    reg         rst_n;
    wire [31:0] pc;
    wire [31:0] instr;
    wire [31:0] alu_y;
    wire        mem_we;
    wire [31:0] mem_addr;
    wire [31:0] mem_wdata;
    wire [31:0] mem_rdata;

    integer errors;
    integer idx;
    reg     seen_srli;
    reg     seen_srl;
    reg     seen_bad_f7;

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

    // R 型指令编码：{funct7, rs2, rs1, funct3, rd, opcode=0110011}
    function [31:0] enc_r;
        input [6:0] f7;
        input [4:0] rs2;
        input [4:0] rs1;
        input [2:0] f3;
        input [4:0] rd;
        begin
            enc_r = {f7, rs2, rs1, f3, rd, 7'b0110011};
        end
    endfunction

    // I 型指令编码：{imm[11:0], rs1, funct3, rd, opcode}
    function [31:0] enc_i;
        input [11:0] imm12;
        input [4:0]  rs1;
        input [2:0]  f3;
        input [4:0]  rd;
        input [6:0]  op;
        begin
            enc_i = {imm12, rs1, f3, rd, op};
        end
    endfunction

    // I 型移位编码：{funct7, shamt[4:0], rs1, funct3, rd, opcode=0010011}
    function [31:0] enc_i_shift;
        input [6:0] f7;
        input [4:0] shamt;
        input [4:0] rs1;
        input [2:0] f3;
        input [4:0] rd;
        begin
            enc_i_shift = {f7, shamt, rs1, f3, rd, 7'b0010011};
        end
    endfunction

    // U 型指令编码：{imm[31:12], rd, opcode}
    function [31:0] enc_u;
        input [19:0] imm20;
        input [4:0]  rd;
        input [6:0]  op;
        begin
            enc_u = {imm20, rd, op};
        end
    endfunction

    // 寄存器值比对，使用 !== 确保 x/z 也会判失败
    task chk_reg;
        input [4:0]   r;
        input [31:0]  exp;
        input [255:0] tag;
        begin
            if (u_cpu.u_regfile.regs[r] !== exp) begin
                $display("FAIL [%0s]: x%0d=0x%08h exp=0x%08h",
                         tag, r, u_cpu.u_regfile.regs[r], exp);
                errors = errors + 1;
            end else begin
                $display("PASS [%0s]: x%0d=0x%08h", tag, r, u_cpu.u_regfile.regs[r]);
            end
        end
    endtask

    // 译码控制信号核对
    task chk_ctrl;
        input [255:0] tag;
        input         exp_reg_we;
        input         exp_mem_we;
        input [1:0]   exp_wb_sel;
        input [2:0]   exp_imm_sel;
        input [3:0]   exp_alu_op;
        input [1:0]   exp_alu_a_sel;
        input         exp_alu_b_sel;
        input [2:0]   exp_branch_op;
        input [1:0]   exp_jump;
        input [2:0]   exp_mem_op;
        input         exp_halt;
        begin
            if ({u_cpu.reg_we, u_cpu.mem_we_i, u_cpu.wb_sel, u_cpu.imm_sel,
                 u_cpu.alu_op, u_cpu.alu_a_sel, u_cpu.alu_b_sel,
                 u_cpu.branch_op, u_cpu.jump, u_cpu.mem_op, u_cpu.halt} !==
                {exp_reg_we, exp_mem_we, exp_wb_sel, exp_imm_sel,
                 exp_alu_op, exp_alu_a_sel, exp_alu_b_sel,
                 exp_branch_op, exp_jump, exp_mem_op, exp_halt}) begin
                $display("FAIL [%0s ctrl]: got reg_we=%b mem_we=%b wb_sel=%b imm_sel=%b alu_op=%b alu_a_sel=%b alu_b_sel=%b branch_op=%b jump=%b mem_op=%b halt=%b",
                         tag, u_cpu.reg_we, u_cpu.mem_we_i, u_cpu.wb_sel, u_cpu.imm_sel,
                         u_cpu.alu_op, u_cpu.alu_a_sel, u_cpu.alu_b_sel,
                         u_cpu.branch_op, u_cpu.jump, u_cpu.mem_op, u_cpu.halt);
                errors = errors + 1;
            end else begin
                $display("PASS [%0s ctrl]: reg_we=%b mem_we=%b wb_sel=%b imm_sel=%b alu_op=%b alu_a_sel=%b alu_b_sel=%b branch_op=%b jump=%b mem_op=%b halt=%b",
                         tag, u_cpu.reg_we, u_cpu.mem_we_i, u_cpu.wb_sel, u_cpu.imm_sel,
                         u_cpu.alu_op, u_cpu.alu_a_sel, u_cpu.alu_b_sel,
                         u_cpu.branch_op, u_cpu.jump, u_cpu.mem_op, u_cpu.halt);
            end
        end
    endtask

    // 在执行拍上升沿前采样关键指令的控制信号与数据通路值
    always @(posedge clk) begin
        if (rst_n) begin
            if (pc === 32'h0000_0034 && !seen_srli) begin
                seen_srli = 1'b1;
                chk_ctrl("srli x13,x1,4",
                         1'b1, 1'b0, 2'b00, 3'b000, 4'b0110,
                         2'b00, 1'b1, 3'b000, 2'b00, 3'b010, 1'b0);
                if (u_cpu.alu_a !== 32'h8000_0000 || u_cpu.alu_b !== 32'h0000_0004 ||
                    alu_y !== 32'h0800_0000 || u_cpu.wdata !== 32'h0800_0000 ||
                    u_cpu.pc_next !== 32'h0000_0038) begin
                    $display("FAIL [srli datapath]: a=0x%08h b=0x%08h y=0x%08h wdata=0x%08h pc_next=0x%08h",
                             u_cpu.alu_a, u_cpu.alu_b, alu_y, u_cpu.wdata, u_cpu.pc_next);
                    errors = errors + 1;
                end else begin
                    $display("PASS [srli datapath]: pc=0x%08h instr=0x%08h a=0x%08h b=0x%08h y=0x%08h wdata=0x%08h pc_next=0x%08h",
                             pc, instr, u_cpu.alu_a, u_cpu.alu_b, alu_y, u_cpu.wdata, u_cpu.pc_next);
                end
            end

            if (pc === 32'h0000_0050 && !seen_srl) begin
                seen_srl = 1'b1;
                chk_ctrl("srl x20,x1,x5",
                         1'b1, 1'b0, 2'b00, 3'b000, 4'b0110,
                         2'b00, 1'b0, 3'b000, 2'b00, 3'b010, 1'b0);
                if (u_cpu.alu_a !== 32'h8000_0000 || u_cpu.alu_b !== 32'h0000_0004 ||
                    alu_y !== 32'h0800_0000 || u_cpu.wdata !== 32'h0800_0000 ||
                    u_cpu.pc_next !== 32'h0000_0054) begin
                    $display("FAIL [srl datapath]: a=0x%08h b=0x%08h y=0x%08h wdata=0x%08h pc_next=0x%08h",
                             u_cpu.alu_a, u_cpu.alu_b, alu_y, u_cpu.wdata, u_cpu.pc_next);
                    errors = errors + 1;
                end else begin
                    $display("PASS [srl datapath]: pc=0x%08h instr=0x%08h a=0x%08h b=0x%08h y=0x%08h wdata=0x%08h pc_next=0x%08h",
                             pc, instr, u_cpu.alu_a, u_cpu.alu_b, alu_y, u_cpu.wdata, u_cpu.pc_next);
                end
            end

            if (pc === 32'h0000_0078 && !seen_bad_f7) begin
                seen_bad_f7 = 1'b1;
                chk_ctrl("illegal srli f7",
                         1'b0, 1'b0, 2'b00, 3'b000, 4'b0000,
                         2'b00, 1'b1, 3'b000, 2'b00, 3'b010, 1'b0);
            end
        end
    end

    initial begin
        errors      = 0;
        idx         = 0;
        seen_srli   = 1'b0;
        seen_srl    = 1'b0;
        seen_bad_f7 = 1'b0;

        // ---- 准备操作数 ----
        // 0x00: lui  x1, 0x80000           -> x1  = 0x8000_0000 (-2^31)
        u_cpu.u_imem.mem[idx] = enc_u(20'h80000, 5'd1, 7'b0110111); idx = idx + 1;
        // 0x04: addi x2, x0, -1            -> x2  = 0xFFFF_FFFF (-1)
        u_cpu.u_imem.mem[idx] = enc_i(12'hFFF, 5'd0, 3'b000, 5'd2, 7'b0010011); idx = idx + 1;
        // 0x08: lui  x3, 0x12345           -> x3  = 0x1234_5000
        u_cpu.u_imem.mem[idx] = enc_u(20'h12345, 5'd3, 7'b0110111); idx = idx + 1;
        // 0x0C: addi x3, x3, 0x678         -> x3  = 0x1234_5678
        u_cpu.u_imem.mem[idx] = enc_i(12'h678, 5'd3, 3'b000, 5'd3, 7'b0010011); idx = idx + 1;
        // 0x10: addi x4, x0, 0             -> x4  = 0 (移位量极值 0)
        u_cpu.u_imem.mem[idx] = enc_i(12'h000, 5'd0, 3'b000, 5'd4, 7'b0010011); idx = idx + 1;
        // 0x14: addi x5, x0, 4             -> x5  = 4
        u_cpu.u_imem.mem[idx] = enc_i(12'h004, 5'd0, 3'b000, 5'd5, 7'b0010011); idx = idx + 1;
        // 0x18: addi x6, x0, 31            -> x6  = 31 (移位量极值 31)
        u_cpu.u_imem.mem[idx] = enc_i(12'h01F, 5'd0, 3'b000, 5'd6, 7'b0010011); idx = idx + 1;
        // 0x1C: addi x7, x0, 32            -> x7  = 32 (低 5 位 = 0)
        u_cpu.u_imem.mem[idx] = enc_i(12'h020, 5'd0, 3'b000, 5'd7, 7'b0010011); idx = idx + 1;
        // 0x20: addi x8, x0, 36            -> x8  = 36 (低 5 位 = 4)
        u_cpu.u_imem.mem[idx] = enc_i(12'h024, 5'd0, 3'b000, 5'd8, 7'b0010011); idx = idx + 1;
        // 0x24: addi x9, x0, 63            -> x9  = 63 (低 5 位 = 31)
        u_cpu.u_imem.mem[idx] = enc_i(12'h03F, 5'd0, 3'b000, 5'd9, 7'b0010011); idx = idx + 1;
        // 0x28: addi x10, x0, -1           -> x10 = 0xFFFF_FFFF (低 5 位 = 31)
        u_cpu.u_imem.mem[idx] = enc_i(12'hFFF, 5'd0, 3'b000, 5'd10, 7'b0010011); idx = idx + 1;

        // ---- srli (I 型) 用例 ----
        // 0x2C: srli x11, x1, 0            -> 0x8000_0000 (shamt=0)
        u_cpu.u_imem.mem[idx] = enc_i_shift(7'b0000000, 5'd0, 5'd1, 3'b101, 5'd11); idx = idx + 1;
        // 0x30: srli x12, x1, 1            -> 0x4000_0000 (负数补 0)
        u_cpu.u_imem.mem[idx] = enc_i_shift(7'b0000000, 5'd1, 5'd1, 3'b101, 5'd12); idx = idx + 1;
        // 0x34: srli x13, x1, 4            -> 0x0800_0000 (负数补 0，采样全通路)
        u_cpu.u_imem.mem[idx] = enc_i_shift(7'b0000000, 5'd4, 5'd1, 3'b101, 5'd13); idx = idx + 1;
        // 0x38: srli x14, x1, 31           -> 0x0000_0001 (shamt=31 极值)
        u_cpu.u_imem.mem[idx] = enc_i_shift(7'b0000000, 5'd31, 5'd1, 3'b101, 5'd14); idx = idx + 1;
        // 0x3C: srli x15, x2, 16           -> 0x0000_FFFF (全 1 负数补 0)
        u_cpu.u_imem.mem[idx] = enc_i_shift(7'b0000000, 5'd16, 5'd2, 3'b101, 5'd15); idx = idx + 1;
        // 0x40: srli x16, x3, 8            -> 0x0012_3456 (普通正数)
        u_cpu.u_imem.mem[idx] = enc_i_shift(7'b0000000, 5'd8, 5'd3, 3'b101, 5'd16); idx = idx + 1;

        // ---- 与算术右移 srai / sra 对照 ----
        // 0x44: srai x17, x1, 4            -> 0xF800_0000 (高位补 1，区分 srli)
        u_cpu.u_imem.mem[idx] = enc_i_shift(7'b0100000, 5'd4, 5'd1, 3'b101, 5'd17); idx = idx + 1;
        // 0x48: sra  x18, x1, x5           -> 0xF800_0000 (高位补 1，区分 srl)
        u_cpu.u_imem.mem[idx] = enc_r(7'b0100000, 5'd5, 5'd1, 3'b101, 5'd18); idx = idx + 1;

        // ---- srl (R 型) 用例 ----
        // 0x4C: srl  x19, x1, x4           -> 0x8000_0000 (移位量 0 极值)
        u_cpu.u_imem.mem[idx] = enc_r(7'b0000000, 5'd4, 5'd1, 3'b101, 5'd19); idx = idx + 1;
        // 0x50: srl  x20, x1, x5           -> 0x0800_0000 (负数补 0，采样全通路)
        u_cpu.u_imem.mem[idx] = enc_r(7'b0000000, 5'd5, 5'd1, 3'b101, 5'd20); idx = idx + 1;
        // 0x54: srl  x21, x1, x6           -> 0x0000_0001 (移位量 31 极值)
        u_cpu.u_imem.mem[idx] = enc_r(7'b0000000, 5'd6, 5'd1, 3'b101, 5'd21); idx = idx + 1;
        // 0x58: srl  x22, x1, x7           -> 0x8000_0000 (32 -> 低 5 位为 0)
        u_cpu.u_imem.mem[idx] = enc_r(7'b0000000, 5'd7, 5'd1, 3'b101, 5'd22); idx = idx + 1;
        // 0x5C: srl  x23, x1, x8           -> 0x0800_0000 (36 -> 低 5 位为 4)
        u_cpu.u_imem.mem[idx] = enc_r(7'b0000000, 5'd8, 5'd1, 3'b101, 5'd23); idx = idx + 1;
        // 0x60: srl  x24, x1, x9           -> 0x0000_0001 (63 -> 低 5 位为 31)
        u_cpu.u_imem.mem[idx] = enc_r(7'b0000000, 5'd9, 5'd1, 3'b101, 5'd24); idx = idx + 1;
        // 0x64: srl  x25, x2, x10          -> 0x0000_0001 (0xFFFFFFFF -> 低 5 位为 31)
        u_cpu.u_imem.mem[idx] = enc_r(7'b0000000, 5'd10, 5'd2, 3'b101, 5'd25); idx = idx + 1;
        // 0x68: srl  x26, x3, x5           -> 0x0123_4567 (普通正数)
        u_cpu.u_imem.mem[idx] = enc_r(7'b0000000, 5'd5, 5'd3, 3'b101, 5'd26); idx = idx + 1;

        // ---- x0 保护与非法 funct7 防护 ----
        // 0x6C: srl  x0, x1, x5            -> x0 恒为 0
        u_cpu.u_imem.mem[idx] = enc_r(7'b0000000, 5'd5, 5'd1, 3'b101, 5'd0); idx = idx + 1;
        // 0x70: srli x0, x2, 4             -> x0 恒为 0
        u_cpu.u_imem.mem[idx] = enc_i_shift(7'b0000000, 5'd4, 5'd2, 3'b101, 5'd0); idx = idx + 1;
        // 0x74: addi x27, x0, 0x55         -> x27 = 0x0000_0055
        u_cpu.u_imem.mem[idx] = enc_i(12'h055, 5'd0, 3'b000, 5'd27, 7'b0010011); idx = idx + 1;
        // 0x78: 非法 srli (funct7=0000001) -> reg_we=0, x27 保持 0x55
        u_cpu.u_imem.mem[idx] = enc_i_shift(7'b0000001, 5'd4, 5'd1, 3'b101, 5'd27); idx = idx + 1;

        // ---- 停机 ----
        // 0x7C: ebreak                     -> halt=1, PC 定格在 0x7C
        u_cpu.u_imem.mem[idx] = 32'h0010_0073; idx = idx + 1;
        // 0x80: addi x28, x0, 99           -> 不应执行
        u_cpu.u_imem.mem[idx] = enc_i(12'h063, 5'd0, 3'b000, 5'd28, 7'b0010011); idx = idx + 1;

        rst_n = 1'b0;
        #22;
        rst_n = 1'b1;

        repeat (40) @(posedge clk);
        #1;

        chk_reg(5'd11, 32'h8000_0000, "srli shamt=0");
        chk_reg(5'd12, 32'h4000_0000, "srli neg shamt=1");
        chk_reg(5'd13, 32'h0800_0000, "srli neg shamt=4");
        chk_reg(5'd14, 32'h0000_0001, "srli neg shamt=31");
        chk_reg(5'd15, 32'h0000_FFFF, "srli all1 shamt=16");
        chk_reg(5'd16, 32'h0012_3456, "srli pos shamt=8");
        chk_reg(5'd17, 32'hF800_0000, "srai neg ref=4");
        chk_reg(5'd18, 32'hF800_0000, "sra  neg ref=4");

        chk_reg(5'd19, 32'h8000_0000, "srl shamt=0");
        chk_reg(5'd20, 32'h0800_0000, "srl neg shamt=4");
        chk_reg(5'd21, 32'h0000_0001, "srl neg shamt=31");
        chk_reg(5'd22, 32'h8000_0000, "srl mask 32->0");
        chk_reg(5'd23, 32'h0800_0000, "srl mask 36->4");
        chk_reg(5'd24, 32'h0000_0001, "srl mask 63->31");
        chk_reg(5'd25, 32'h0000_0001, "srl mask -1->31");
        chk_reg(5'd26, 32'h0123_4567, "srl pos shamt=4");

        chk_reg(5'd0,  32'h0000_0000, "x0 write protect");
        chk_reg(5'd27, 32'h0000_0055, "illegal f7 keep");
        chk_reg(5'd28, 32'h0000_0000, "ebreak skip");

        if (!seen_srli || !seen_srl || !seen_bad_f7) begin
            $display("FAIL [sample miss]: seen_srli=%b seen_srl=%b seen_bad_f7=%b",
                     seen_srli, seen_srl, seen_bad_f7);
            errors = errors + 1;
        end

        if (pc !== 32'h0000_007C) begin
            $display("FAIL [ebreak halt]: pc=0x%08h exp=0x0000007c", pc);
            errors = errors + 1;
        end else begin
            $display("PASS [ebreak halt]: pc=0x%08h", pc);
        end

        if (errors == 0)
            $display("=== tb_r2_06_srl_srli PASS: 0 error ===");
        else
            $display("=== tb_r2_06_srl_srli FAIL: %0d error ===", errors);

        $finish;
    end

endmodule
