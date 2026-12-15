//==========================================================
// 文件名  : pc.v
// 模块名  : pc
// 功能    : 32 位程序计数器，异步低有效复位，支持 halt 停机保持
// 日期    : 2026-12-15
// 接口版本: v2.0（docs/interface.md §2.1）
//==========================================================
`timescale 1ns / 1ps

module pc (
    input  wire        clk,
    input  wire        rst_n,
    input  wire        halt,
    input  wire [31:0] pc_next,
    output reg  [31:0] pc
);

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            pc <= 32'd0;
        end else if (!halt) begin
            pc <= pc_next;
        end
    end

endmodule
