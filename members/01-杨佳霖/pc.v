//==========================================================
// 文件名  : pc.v
// 模块名  : pc
// 功能    : 32 位程序计数器，异步低有效复位，上升沿装入下一地址
// 作者    : 杨佳霖（01）
// 日期    : 2026-12-14
// 接口版本: v1.0（docs/interface.md §2.1）
// 说明    : 根据冻结接口契约独立重写，不附加暂停或地址自增逻辑。
//==========================================================
`timescale 1ns / 1ps

module pc (
    input  wire        clk,
    input  wire        rst_n,
    input  wire [31:0] pc_next,
    output reg  [31:0] pc
);

    always @(posedge clk or negedge rst_n) begin
        if (rst_n == 1'b0) begin
            pc <= 32'd0;
        end else begin
            pc <= pc_next;
        end
    end

endmodule
