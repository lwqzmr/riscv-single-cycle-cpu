//==========================================================
// 文件名  : cpu_top.v
// 模块名  : cpu_top
// 功能    : 完整 RV32IM（48 条指令）单周期 CPU 顶层集成（10 模块）
// 日期    : 2026-12-16
// 接口版本: v2.1（docs/interface.md §2.9，对外观测端口与 v1.0/v2.0 完全兼容）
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

    wire [31:0] pc_i;
    wire [31:0] instr_i;
    wire [31:0] alu_y_i;
    wire        mem_we_i;
    wire [31:0] mem_rdata_i;

    wire [31:0] pc_next;
    wire [31:0] pc_plus4;
    wire [31:0] jump_target;
    wire [31:0] rs1_data;
    wire [31:0] rs2_data;
    wire [31:0] imm;
    wire [31:0] alu_a;
    wire [31:0] alu_b;
    wire [31:0] mul_y;
    wire [31:0] wdata;

    wire        reg_we;
    wire [1:0]  wb_sel;
    wire [2:0]  imm_sel;
    wire [3:0]  alu_op;
    wire [1:0]  alu_a_sel;
    wire        alu_b_sel;
    wire [2:0]  branch_op;
    wire [1:0]  jump;
    wire [2:0]  mem_op;
    wire [2:0]  mul_op;
    wire        halt;
    wire        branch_taken;
    wire        pc_sel;

    // ---------------- 1. 取指 ----------------
    pc u_pc (
        .clk     (clk),
        .rst_n   (rst_n),
        .halt    (halt),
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
        .alu_a_sel (alu_a_sel),
        .alu_b_sel (alu_b_sel),
        .branch_op (branch_op),
        .jump      (jump),
        .mem_op    (mem_op),
        .mul_op    (mul_op),
        .halt      (halt)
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
    // ALU A 口三选一：00=rs1_data / 01=pc / 10=0（lui 专用）
    assign alu_a = (alu_a_sel == 2'b01) ? pc_i   :
                   (alu_a_sel == 2'b10) ? 32'd0  : rs1_data;
    assign alu_b = alu_b_sel ? imm : rs2_data;

    alu u_alu (
        .a      (alu_a),
        .b      (alu_b),
        .alu_op (alu_op),
        .y      (alu_y_i)
    );

    mul_unit u_mul_unit (
        .a      (rs1_data),
        .b      (rs2_data),
        .mul_op (mul_op),
        .y      (mul_y)
    );

    branch_unit u_branch_unit (
        .a         (rs1_data),
        .b         (rs2_data),
        .branch_op (branch_op),
        .taken     (branch_taken)
    );

    // ---------------- 5. 访存 ----------------
    assign mem_addr  = alu_y_i;
    assign mem_wdata = rs2_data;

    dmem u_dmem (
        .clk    (clk),
        .mem_we (mem_we_i),
        .mem_op (mem_op),
        .addr   (mem_addr),
        .wdata  (mem_wdata),
        .rdata  (mem_rdata_i)
    );

    // ---------------- 6. 写回（四选一：00 ALU / 01 MEM / 10 PC+4 / 11 MUL） ----------------
    assign wdata = (wb_sel == 2'b01) ? mem_rdata_i :
                   (wb_sel == 2'b10) ? pc_plus4    :
                   (wb_sel == 2'b11) ? mul_y       : alu_y_i;

    // ---------------- 7. 下一条 PC ----------------
    assign pc_plus4    = pc_i + 32'd4;
    // jalr（jump==2'b10）按 RISC-V 规范必须清除目标地址最低位
    assign jump_target = (jump == 2'b10) ? {alu_y_i[31:1], 1'b0} : alu_y_i;
    assign pc_sel      = (jump != 2'b00) | branch_taken;
    assign pc_next     = pc_sel ? jump_target : pc_plus4;

    // ---------------- 8. 观测端口 ----------------
    assign pc        = pc_i;
    assign instr     = instr_i;
    assign alu_y     = alu_y_i;
    assign mem_we    = mem_we_i;
    assign mem_rdata = mem_rdata_i;

endmodule
