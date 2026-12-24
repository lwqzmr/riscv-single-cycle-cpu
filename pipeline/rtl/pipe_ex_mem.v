//==========================================================
// 文件名  : pipe_ex_mem.v
// 模块名  : pipe_ex_mem
// 功能    : EX/MEM 流水段寄存器
//           fwd_val 统一携带 EX 级产生的结果（ALU / MUL / PC+4），供前递与写回
//==========================================================
`timescale 1ns / 1ps

module pipe_ex_mem (
    input  wire        clk,
    input  wire        rst_n,
    input  wire [31:0] ex_pc,
    input  wire [31:0] ex_alu_y,
    input  wire [31:0] ex_fwd_val,
    input  wire [31:0] ex_rs2_fwd,
    input  wire [4:0]  ex_rd,
    input  wire        ex_reg_we,
    input  wire        ex_mem_we,
    input  wire [1:0]  ex_wb_sel,
    input  wire [2:0]  ex_mem_op,
    input  wire        ex_halt,
    output reg  [31:0] mem_pc,
    output reg  [31:0] mem_alu_y,
    output reg  [31:0] mem_fwd_val,
    output reg  [31:0] mem_wdata,
    output reg  [4:0]  mem_rd,
    output reg         mem_reg_we,
    output reg         mem_mem_we,
    output reg  [1:0]  mem_wb_sel,
    output reg  [2:0]  mem_mem_op,
    output reg         mem_halt
);

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            mem_pc      <= 32'd0;
            mem_alu_y   <= 32'd0;
            mem_fwd_val <= 32'd0;
            mem_wdata   <= 32'd0;
            mem_rd      <= 5'd0;
            mem_reg_we  <= 1'b0;
            mem_mem_we  <= 1'b0;
            mem_wb_sel  <= 2'b00;
            mem_mem_op  <= 3'b010;
            mem_halt    <= 1'b0;
        end else begin
            mem_pc      <= ex_pc;
            mem_alu_y   <= ex_alu_y;
            mem_fwd_val <= ex_fwd_val;
            mem_wdata   <= ex_rs2_fwd;
            mem_rd      <= ex_rd;
            mem_reg_we  <= ex_reg_we;
            mem_mem_we  <= ex_mem_we;
            mem_wb_sel  <= ex_wb_sel;
            mem_mem_op  <= ex_mem_op;
            mem_halt    <= ex_halt;
        end
    end

endmodule
