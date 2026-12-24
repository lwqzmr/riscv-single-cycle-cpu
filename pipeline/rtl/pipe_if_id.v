//==========================================================
// 文件名  : pipe_if_id.v
// 模块名  : pipe_if_id
// 功能    : IF/ID 流水段寄存器，支持 stall 保持与 flush 清为 nop
// 规范    : 纯 Verilog-2001，异步低有效复位，优先级 !rst_n > flush > !stall
//==========================================================
`timescale 1ns / 1ps

module pipe_if_id (
    input  wire        clk,
    input  wire        rst_n,
    input  wire        stall,
    input  wire        flush,
    input  wire [31:0] if_pc,
    input  wire [31:0] if_pc_plus4,
    input  wire [31:0] if_instr,
    output reg  [31:0] id_pc,
    output reg  [31:0] id_pc_plus4,
    output reg  [31:0] id_instr
);

    localparam [31:0] NOP = 32'h0000_0013;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            id_pc       <= 32'd0;
            id_pc_plus4 <= 32'd0;
            id_instr    <= NOP;
        end else if (flush) begin
            id_pc       <= 32'd0;
            id_pc_plus4 <= 32'd0;
            id_instr    <= NOP;
        end else if (!stall) begin
            id_pc       <= if_pc;
            id_pc_plus4 <= if_pc_plus4;
            id_instr    <= if_instr;
        end
    end

endmodule
