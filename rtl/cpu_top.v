//==========================================================
// 文件名  : cpu_top.v
// 模块名  : cpu_top
// 功能    : 单周期 RISC-V CPU 顶层接线（**不是空壳**，是本阶段唯一真逻辑）
// 作者    : 集成（全组只有集成能改本文件）
// 日期    : 2026-12-01
// 接口版本: v1.0（docs/interface.md §2.9）
// 说明    : 本文件只做三件事：例化 8 个模块、连内部线、算两个二选一。
//           端口逐字照契约，不许增删。
//==========================================================
`timescale 1ns / 1ps

module cpu_top (
    input  wire        clk,
    input  wire        rst_n,
    output wire [31:0] pc,
    output wire [31:0] instr,
    output wire [31:0] alu_y,
    output wire        mem_we,
    output wire [31:0] mem_addr,
    output wire [31:0] mem_wdata,
    output wire [31:0] mem_rdata
);

    // ---------------- 内部连线 ----------------
    wire [31:0] pc_i;
    wire [31:0] instr_i;
    wire [31:0] alu_y_i;
    wire        mem_we_i;
    wire [31:0] mem_rdata_i;

    wire [31:0] pc_next;
    wire [31:0] pc_plus4;
    wire [31:0] rs1_data;
    wire [31:0] rs2_data;
    wire [31:0] imm;
    wire [31:0] alu_a;
    wire [31:0] alu_b;
    wire [31:0] wdata;

    wire        reg_we;
    wire        alu_b_sel;
    wire        jump;
    wire        branch_taken;
    wire        pc_sel;
    wire [1:0]  wb_sel;
    wire [1:0]  imm_sel;
    wire [2:0]  alu_op;
    wire [1:0]  branch_op;

    // ---------------- 1. 取指 ----------------
    pc u_pc (
        .clk     (clk),
        .rst_n   (rst_n),
        .pc_next (pc_next),
        .pc      (pc_i)
    );

    imem u_imem (
        .addr  (pc_i),
        .instr (instr_i)
    );

    // ---------------- 2. 译码 ----------------
    decoder u_decoder (
        .instr     (instr_i),
        .reg_we    (reg_we),
        .mem_we    (mem_we_i),
        .wb_sel    (wb_sel),
        .imm_sel   (imm_sel),
        .alu_op    (alu_op),
        .alu_b_sel (alu_b_sel),
        .branch_op (branch_op),
        .jump      (jump)
    );

    imm_gen u_imm_gen (
        .instr   (instr_i),
        .imm_sel (imm_sel),
        .imm     (imm)
    );

    // ---------------- 3. 读寄存器 ----------------
    regfile u_regfile (
        .clk      (clk),
        .reg_we   (reg_we),
        .rs1      (instr_i[19:15]),
        .rs2      (instr_i[24:20]),
        .rd       (instr_i[11:7]),
        .wdata    (wdata),
        .rs1_data (rs1_data),
        .rs2_data (rs2_data)
    );

    // ---------------- 4. 执行 ----------------
    // 二选一之一：A 口平时接 rs1；分支/跳转时接 pc，用来算目标地址 pc+imm
    assign alu_a = (jump || (branch_op != 2'b00)) ? pc_i : rs1_data;
    // B 口：0 接 rs2，1 接立即数（sw 的地址、分支目标都靠这一路）
    assign alu_b = alu_b_sel ? imm : rs2_data;

    alu u_alu (
        .a      (alu_a),
        .b      (alu_b),
        .alu_op (alu_op),
        .y      (alu_y_i)
    );

    branch_unit u_branch_unit (
        .a         (rs1_data),
        .b         (rs2_data),
        .branch_op (branch_op),
        .taken     (branch_taken)
    );

    // ---------------- 5. 访存 ----------------
    assign mem_addr  = alu_y_i;     // 地址由 ALU 算：rs1 + imm
    assign mem_wdata = rs2_data;    // 要存的数永远是 rs2

    dmem u_dmem (
        .clk     (clk),
        .mem_we  (mem_we_i),
        .addr    (mem_addr),
        .wdata   (mem_wdata),
        .rdata   (mem_rdata_i)
    );

    // ---------------- 6. 写回 ----------------
    // 三选一：00 = ALU 结果 / 01 = 内存读出 / 10 = PC+4（jal 专用）
    assign wdata = (wb_sel == 2'b01) ? mem_rdata_i :
                   (wb_sel == 2'b10) ? pc_plus4   : alu_y_i;

    // ---------------- 7. 下一条 PC ----------------
    assign pc_plus4 = pc_i + 32'd4;
    assign pc_sel   = jump | branch_taken;          // 不在 decoder 里，顶层算
    assign pc_next  = pc_sel ? alu_y_i : pc_plus4;

    // ---------------- 8. 观测端口 ----------------
    assign pc        = pc_i;
    assign instr     = instr_i;
    assign alu_y     = alu_y_i;
    assign mem_we    = mem_we_i;
    assign mem_rdata = mem_rdata_i;

endmodule
