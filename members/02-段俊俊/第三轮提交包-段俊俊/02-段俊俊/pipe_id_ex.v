//==========================================================
// 文件名  : pipe_id_ex.v
// 模块名  : pipe_id_ex
// 功能    : 5 级流水线 ID/EX 段寄存器：异步低有效复位，flush 时
//           清除全部控制信号并插入气泡，正常拍 19 路信号原样透传
// 作者    : 段俊俊（02）
// 日期    : 2026-12-26
// 接口版本: pipeline/docs/pipeline_interface.md v1.0 §1.2
//==========================================================
`timescale 1ns / 1ps

module pipe_id_ex (
    input  wire        clk,
    input  wire        rst_n,
    input  wire        flush,
    // ---- 来自 ID 级的数据与寄存器编号 ----
    input  wire [31:0] id_pc,
    input  wire [31:0] id_pc_plus4,
    input  wire [31:0] id_rs1_data,
    input  wire [31:0] id_rs2_data,
    input  wire [31:0] id_imm,
    input  wire [4:0]  id_rs1,
    input  wire [4:0]  id_rs2,
    input  wire [4:0]  id_rd,
    // ---- 来自 ID 级的控制信号 ----
    input  wire        id_reg_we,
    input  wire        id_mem_we,
    input  wire [1:0]  id_wb_sel,
    input  wire [3:0]  id_alu_op,
    input  wire [1:0]  id_alu_a_sel,
    input  wire        id_alu_b_sel,
    input  wire [2:0]  id_branch_op,
    input  wire [1:0]  id_jump,
    input  wire [2:0]  id_mem_op,
    input  wire [2:0]  id_mul_op,
    input  wire        id_halt,
    // ---- 送往 EX 级的 19 路输出 ----
    output reg  [31:0] ex_pc,
    output reg  [31:0] ex_pc_plus4,
    output reg  [31:0] ex_rs1_data,
    output reg  [31:0] ex_rs2_data,
    output reg  [31:0] ex_imm,
    output reg  [4:0]  ex_rs1,
    output reg  [4:0]  ex_rs2,
    output reg  [4:0]  ex_rd,
    output reg         ex_reg_we,
    output reg         ex_mem_we,
    output reg  [1:0]  ex_wb_sel,
    output reg  [3:0]  ex_alu_op,
    output reg  [1:0]  ex_alu_a_sel,
    output reg         ex_alu_b_sel,
    output reg  [2:0]  ex_branch_op,
    output reg  [1:0]  ex_jump,
    output reg  [2:0]  ex_mem_op,
    output reg  [2:0]  ex_mul_op,
    output reg         ex_halt
);

    // 气泡态：数据与写使能/分支/跳转/停机全部清零，防止被冲刷的指令
    // 误写 regfile / dmem 或误触发跳转；ex_mem_op 保留译码默认整字编码 010
    // （配合 ex_mem_we = 0 不会产生任何写操作，与冻结底座行为一致）。
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n || flush) begin
            ex_pc        <= 32'd0;
            ex_pc_plus4  <= 32'd0;
            ex_rs1_data  <= 32'd0;
            ex_rs2_data  <= 32'd0;
            ex_imm       <= 32'd0;
            ex_rs1       <= 5'd0;
            ex_rs2       <= 5'd0;
            ex_rd        <= 5'd0;
            ex_reg_we    <= 1'b0;
            ex_mem_we    <= 1'b0;
            ex_wb_sel    <= 2'b00;
            ex_alu_op    <= 4'b0000;
            ex_alu_a_sel <= 2'b00;
            ex_alu_b_sel <= 1'b0;
            ex_branch_op <= 3'b000;
            ex_jump      <= 2'b00;
            ex_mem_op    <= 3'b010;
            ex_mul_op    <= 3'b000;
            ex_halt      <= 1'b0;
        end else begin
            ex_pc        <= id_pc;
            ex_pc_plus4  <= id_pc_plus4;
            ex_rs1_data  <= id_rs1_data;
            ex_rs2_data  <= id_rs2_data;
            ex_imm       <= id_imm;
            ex_rs1       <= id_rs1;
            ex_rs2       <= id_rs2;
            ex_rd        <= id_rd;
            ex_reg_we    <= id_reg_we;
            ex_mem_we    <= id_mem_we;
            ex_wb_sel    <= id_wb_sel;
            ex_alu_op    <= id_alu_op;
            ex_alu_a_sel <= id_alu_a_sel;
            ex_alu_b_sel <= id_alu_b_sel;
            ex_branch_op <= id_branch_op;
            ex_jump      <= id_jump;
            ex_mem_op    <= id_mem_op;
            ex_mul_op    <= id_mul_op;
            ex_halt      <= id_halt;
        end
    end

endmodule