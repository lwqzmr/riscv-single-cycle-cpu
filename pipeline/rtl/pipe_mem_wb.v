//==========================================================
// 文件名  : pipe_mem_wb.v
// 模块名  : pipe_mem_wb
// 功能    : MEM/WB 流水段寄存器
//==========================================================
`timescale 1ns / 1ps

module pipe_mem_wb (
    input  wire        clk,
    input  wire        rst_n,
    input  wire [31:0] mem_pc,
    input  wire [31:0] mem_fwd_val,
    input  wire [31:0] mem_rdata,
    input  wire [4:0]  mem_rd,
    input  wire        mem_reg_we,
    input  wire [1:0]  mem_wb_sel,
    input  wire        mem_halt,
    output reg  [31:0] wb_pc,
    output reg  [31:0] wb_fwd_val,
    output reg  [31:0] wb_mem_rdata,
    output reg  [4:0]  wb_rd,
    output reg         wb_reg_we,
    output reg  [1:0]  wb_wb_sel,
    output reg         wb_halt
);

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            wb_pc        <= 32'd0;
            wb_fwd_val   <= 32'd0;
            wb_mem_rdata <= 32'd0;
            wb_rd        <= 5'd0;
            wb_reg_we    <= 1'b0;
            wb_wb_sel    <= 2'b00;
            wb_halt      <= 1'b0;
        end else begin
            wb_pc        <= mem_pc;
            wb_fwd_val   <= mem_fwd_val;
            wb_mem_rdata <= mem_rdata;
            wb_rd        <= mem_rd;
            wb_reg_we    <= mem_reg_we;
            wb_wb_sel    <= mem_wb_sel;
            wb_halt      <= mem_halt;
        end
    end

endmodule
