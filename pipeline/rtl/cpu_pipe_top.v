//==========================================================
// 文件名  : cpu_pipe_top.v
// 模块名  : cpu_pipe_top
// 功能    : 5 级顺序流水线 RV32IM（48 条指令）顶层集成
//           100% 复用主干 rtl/ 全部 9 个功能子模块（pc/imem/decoder/
//           imm_gen/regfile/alu/branch_unit/dmem/mul_unit），零改动主干。
//==========================================================
`timescale 1ns / 1ps

module cpu_pipe_top (
    input  wire        clk,
    input  wire        rst_n,
    output wire [31:0] pc,
    output wire [31:0] instr,
    output wire [31:0] alu_y,
    output wire        mem_we,
    output wire [31:0] mem_addr,
    output wire [31:0] mem_wdata,
    output wire [31:0] mem_rdata,
    output wire        halted,
    output wire [31:0] halt_pc,
    output wire        stall_flag,
    output wire        flush_flag
);

    // ================= 1. IF 级 =================
    wire [31:0] if_pc;
    wire [31:0] if_pc_plus4 = if_pc + 32'd4;
    wire [31:0] if_instr;
    wire [31:0] pc_next;

    wire        pc_stall;
    wire        if_id_stall;
    wire        if_id_flush;
    wire        id_ex_flush;
    wire        ex_redirect;
    wire [31:0] ex_jump_target;

    reg         ex_halted_reg;
    reg         wb_halted_reg;
    reg  [31:0] halt_pc_reg;

    assign pc_next = ex_redirect ? ex_jump_target : if_pc_plus4;

    pc u_pc (
        .clk     (clk),
        .rst_n   (rst_n),
        .halt    (pc_stall),
        .pc_next (pc_next),
        .pc      (if_pc)
    );

    imem u_imem (
        .addr  (if_pc),
        .instr (if_instr)
    );

    // ================= IF/ID 段寄存器 =================
    wire [31:0] id_pc;
    wire [31:0] id_pc_plus4;
    wire [31:0] id_instr;

    pipe_if_id u_if_id (
        .clk         (clk),
        .rst_n       (rst_n),
        .stall       (if_id_stall),
        .flush       (if_id_flush),
        .if_pc       (if_pc),
        .if_pc_plus4 (if_pc_plus4),
        .if_instr    (if_instr),
        .id_pc       (id_pc),
        .id_pc_plus4 (id_pc_plus4),
        .id_instr    (id_instr)
    );

    // ================= 2. ID 级 =================
    wire [4:0]  id_rs1 = id_instr[19:15];
    wire [4:0]  id_rs2 = id_instr[24:20];
    wire [4:0]  id_rd  = id_instr[11:7];

    wire        id_reg_we;
    wire        id_mem_we;
    wire [1:0]  id_wb_sel;
    wire [2:0]  id_imm_sel;
    wire [3:0]  id_alu_op;
    wire [1:0]  id_alu_a_sel;
    wire        id_alu_b_sel;
    wire [2:0]  id_branch_op;
    wire [1:0]  id_jump;
    wire [2:0]  id_mem_op;
    wire [2:0]  id_mul_op;
    wire        id_halt;

    decoder u_decoder (
        .instr     (id_instr),
        .reg_we    (id_reg_we),
        .mem_we    (id_mem_we),
        .wb_sel    (id_wb_sel),
        .imm_sel   (id_imm_sel),
        .alu_op    (id_alu_op),
        .alu_a_sel (id_alu_a_sel),
        .alu_b_sel (id_alu_b_sel),
        .branch_op (id_branch_op),
        .jump      (id_jump),
        .mem_op    (id_mem_op),
        .mul_op    (id_mul_op),
        .halt      (id_halt)
    );

    wire [31:0] id_imm;
    imm_gen u_imm_gen (
        .instr   (id_instr),
        .imm_sel (id_imm_sel),
        .imm     (id_imm)
    );

    // 写回阶段信号声明（供 regfile 写回与 WB->ID 内部直通）
    wire        wb_reg_we;
    wire [4:0]  wb_rd;
    wire [31:0] wb_wdata;
    wire [31:0] rf_rs1_data;
    wire [31:0] rf_rs2_data;

    regfile u_regfile (
        .clk      (clk),
        .reg_we   (wb_reg_we),
        .rs1      (id_rs1),
        .rs2      (id_rs2),
        .rd       (wb_rd),
        .wdata    (wb_wdata),
        .rs1_data (rf_rs1_data),
        .rs2_data (rf_rs2_data)
    );

    // WB -> ID 写后读同拍直通（复用单周期 regfile 零改动）
    wire [31:0] id_rs1_data = (wb_reg_we && (wb_rd != 5'd0) && (wb_rd == id_rs1)) ? wb_wdata : rf_rs1_data;
    wire [31:0] id_rs2_data = (wb_reg_we && (wb_rd != 5'd0) && (wb_rd == id_rs2)) ? wb_wdata : rf_rs2_data;

    // 精确判断 ID 级指令是否真正读取 rs1 / rs2，避免无谓的假停顿
    wire id_uses_rs1 = (id_alu_a_sel == 2'b00) && (id_reg_we || id_mem_we) ||
                       (id_branch_op != 3'b000) || (id_jump == 2'b10);
    wire id_uses_rs2 = ((!id_alu_b_sel) && id_reg_we) || id_mem_we ||
                       (id_branch_op != 3'b000) || (id_wb_sel == 2'b11);

    // ================= ID/EX 段寄存器 =================
    wire [31:0] ex_pc;
    wire [31:0] ex_pc_plus4;
    wire [31:0] ex_rs1_data;
    wire [31:0] ex_rs2_data;
    wire [31:0] ex_imm;
    wire [4:0]  ex_rs1;
    wire [4:0]  ex_rs2;
    wire [4:0]  ex_rd;
    wire        ex_reg_we;
    wire        ex_mem_we;
    wire [1:0]  ex_wb_sel;
    wire [3:0]  ex_alu_op;
    wire [1:0]  ex_alu_a_sel;
    wire        ex_alu_b_sel;
    wire [2:0]  ex_branch_op;
    wire [1:0]  ex_jump;
    wire [2:0]  ex_mem_op;
    wire [2:0]  ex_mul_op;
    wire        ex_halt;

    pipe_id_ex u_id_ex (
        .clk          (clk),
        .rst_n        (rst_n),
        .flush        (id_ex_flush),
        .id_pc        (id_pc),
        .id_pc_plus4  (id_pc_plus4),
        .id_rs1_data  (id_rs1_data),
        .id_rs2_data  (id_rs2_data),
        .id_imm       (id_imm),
        .id_rs1       (id_rs1),
        .id_rs2       (id_rs2),
        .id_rd        (id_rd),
        .id_reg_we    (id_reg_we),
        .id_mem_we    (id_mem_we),
        .id_wb_sel    (id_wb_sel),
        .id_alu_op    (id_alu_op),
        .id_alu_a_sel (id_alu_a_sel),
        .id_alu_b_sel (id_alu_b_sel),
        .id_branch_op (id_branch_op),
        .id_jump      (id_jump),
        .id_mem_op    (id_mem_op),
        .id_mul_op    (id_mul_op),
        .id_halt      (id_halt),
        .ex_pc        (ex_pc),
        .ex_pc_plus4  (ex_pc_plus4),
        .ex_rs1_data  (ex_rs1_data),
        .ex_rs2_data  (ex_rs2_data),
        .ex_imm       (ex_imm),
        .ex_rs1       (ex_rs1),
        .ex_rs2       (ex_rs2),
        .ex_rd        (ex_rd),
        .ex_reg_we    (ex_reg_we),
        .ex_mem_we    (ex_mem_we),
        .ex_wb_sel    (ex_wb_sel),
        .ex_alu_op    (ex_alu_op),
        .ex_alu_a_sel (ex_alu_a_sel),
        .ex_alu_b_sel (ex_alu_b_sel),
        .ex_branch_op (ex_branch_op),
        .ex_jump      (ex_jump),
        .ex_mem_op    (ex_mem_op),
        .ex_mul_op    (ex_mul_op),
        .ex_halt      (ex_halt)
    );

    // ================= 3. EX 级（含前递与分支/跳转判决） =================
    wire        mem_reg_we;
    wire [1:0]  mem_wb_sel;
    wire [4:0]  mem_rd;
    wire [31:0] mem_fwd_val;

    wire [1:0]  fwd_a;
    wire [1:0]  fwd_b;

    forwarding_unit u_forwarding (
        .ex_rs1     (ex_rs1),
        .ex_rs2     (ex_rs2),
        .mem_reg_we (mem_reg_we),
        .mem_wb_sel (mem_wb_sel),
        .mem_rd     (mem_rd),
        .wb_reg_we  (wb_reg_we),
        .wb_rd      (wb_rd),
        .fwd_a      (fwd_a),
        .fwd_b      (fwd_b)
    );

    wire [31:0] ex_rs1_fwd = (fwd_a == 2'b10) ? mem_fwd_val :
                             (fwd_a == 2'b01) ? wb_wdata    : ex_rs1_data;
    wire [31:0] ex_rs2_fwd = (fwd_b == 2'b10) ? mem_fwd_val :
                             (fwd_b == 2'b01) ? wb_wdata    : ex_rs2_data;

    wire [31:0] ex_alu_a = (ex_alu_a_sel == 2'b01) ? ex_pc  :
                           (ex_alu_a_sel == 2'b10) ? 32'd0  : ex_rs1_fwd;
    wire [31:0] ex_alu_b = ex_alu_b_sel ? ex_imm : ex_rs2_fwd;

    wire [31:0] ex_alu_y;
    alu u_alu (
        .a      (ex_alu_a),
        .b      (ex_alu_b),
        .alu_op (ex_alu_op),
        .y      (ex_alu_y)
    );

    wire [31:0] ex_mul_y;
    mul_unit u_mul_unit (
        .a      (ex_rs1_fwd),
        .b      (ex_rs2_fwd),
        .mul_op (ex_mul_op),
        .y      (ex_mul_y)
    );

    wire ex_branch_taken;
    branch_unit u_branch_unit (
        .a         (ex_rs1_fwd),
        .b         (ex_rs2_fwd),
        .branch_op (ex_branch_op),
        .taken     (ex_branch_taken)
    );

    assign ex_redirect    = (ex_jump != 2'b00) || ex_branch_taken;
    assign ex_jump_target = (ex_jump == 2'b10) ? {ex_alu_y[31:1], 1'b0} : ex_alu_y;

    // 统一 EX 产出值，供 EX/MEM->EX 前递与最终写回（ALU / MUL / PC+4 全支持前递）
    wire [31:0] ex_fwd_val = (ex_wb_sel == 2'b10) ? ex_pc_plus4 :
                             (ex_wb_sel == 2'b11) ? ex_mul_y    : ex_alu_y;

    wire ex_is_load = ex_reg_we && (ex_wb_sel == 2'b01);

    hazard_unit u_hazard (
        .ex_is_load  (ex_is_load),
        .ex_rd       (ex_rd),
        .id_rs1      (id_rs1),
        .id_rs2      (id_rs2),
        .id_uses_rs1 (id_uses_rs1),
        .id_uses_rs2 (id_uses_rs2),
        .ex_redirect (ex_redirect),
        .ex_halt     (ex_halt),
        .halted_reg  (ex_halted_reg),
        .pc_stall    (pc_stall),
        .if_id_stall (if_id_stall),
        .if_id_flush (if_id_flush),
        .id_ex_flush (id_ex_flush)
    );

    // ================= EX/MEM 段寄存器 =================
    wire [31:0] mem_pc;
    wire [31:0] mem_alu_y;
    wire [31:0] mem_wdata_i;
    wire        mem_mem_we_i;
    wire [2:0]  mem_mem_op;
    wire        mem_halt;

    pipe_ex_mem u_ex_mem (
        .clk         (clk),
        .rst_n       (rst_n),
        .ex_pc       (ex_pc),
        .ex_alu_y    (ex_alu_y),
        .ex_fwd_val  (ex_fwd_val),
        .ex_rs2_fwd  (ex_rs2_fwd),
        .ex_rd       (ex_rd),
        .ex_reg_we   (ex_reg_we),
        .ex_mem_we   (ex_mem_we),
        .ex_wb_sel   (ex_wb_sel),
        .ex_mem_op   (ex_mem_op),
        .ex_halt     (ex_halt),
        .mem_pc      (mem_pc),
        .mem_alu_y   (mem_alu_y),
        .mem_fwd_val (mem_fwd_val),
        .mem_wdata   (mem_wdata_i),
        .mem_rd      (mem_rd),
        .mem_reg_we  (mem_reg_we),
        .mem_mem_we  (mem_mem_we_i),
        .mem_wb_sel  (mem_wb_sel),
        .mem_mem_op  (mem_mem_op),
        .mem_halt    (mem_halt)
    );

    // ================= 4. MEM 级 =================
    wire [31:0] mem_rdata_i;

    dmem u_dmem (
        .clk    (clk),
        .mem_we (mem_mem_we_i),
        .mem_op (mem_mem_op),
        .addr   (mem_alu_y),
        .wdata  (mem_wdata_i),
        .rdata  (mem_rdata_i)
    );

    // ================= MEM/WB 段寄存器 =================
    wire [31:0] wb_pc;
    wire [31:0] wb_fwd_val;
    wire [31:0] wb_mem_rdata;
    wire [1:0]  wb_wb_sel;
    wire        wb_halt;

    pipe_mem_wb u_mem_wb (
        .clk          (clk),
        .rst_n        (rst_n),
        .mem_pc       (mem_pc),
        .mem_fwd_val  (mem_fwd_val),
        .mem_rdata    (mem_rdata_i),
        .mem_rd       (mem_rd),
        .mem_reg_we   (mem_reg_we),
        .mem_wb_sel   (mem_wb_sel),
        .mem_halt     (mem_halt),
        .wb_pc        (wb_pc),
        .wb_fwd_val   (wb_fwd_val),
        .wb_mem_rdata (wb_mem_rdata),
        .wb_rd        (wb_rd),
        .wb_reg_we    (wb_reg_we),
        .wb_wb_sel    (wb_wb_sel),
        .wb_halt      (wb_halt)
    );

    // ================= 5. WB 级与停机状态锁存 =================
    assign wb_wdata = (wb_wb_sel == 2'b01) ? wb_mem_rdata : wb_fwd_val;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            ex_halted_reg <= 1'b0;
            wb_halted_reg <= 1'b0;
            halt_pc_reg   <= 32'd0;
        end else begin
            if (ex_halt && !ex_halted_reg) begin
                ex_halted_reg <= 1'b1;
                halt_pc_reg   <= ex_pc;
            end
            if (wb_halt) begin
                wb_halted_reg <= 1'b1;
            end
        end
    end

    // ================= 观测端口 =================
    assign pc         = if_pc;
    assign instr      = if_instr;
    assign alu_y      = ex_alu_y;
    assign mem_we     = mem_mem_we_i;
    assign mem_addr   = mem_alu_y;
    assign mem_wdata  = mem_wdata_i;
    assign mem_rdata  = mem_rdata_i;
    assign halted     = wb_halted_reg;
    assign halt_pc    = halt_pc_reg;
    assign stall_flag = if_id_stall;
    assign flush_flag = ex_redirect;

endmodule
