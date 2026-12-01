//==========================================================
// 文件名  : pc.v
// 模块名  : pc
// 功能    : 32 位程序计数器，异步低有效复位，每个上升沿装入 pc_next
// 作者    : 员工四（独立全流程）
// 日期    : 2026-12-01
// 接口版本: v1.0（docs/interface.md §2.1）
// 说明    : 端口逐字照契约。复位期间 pc = 0，释放后每拍随 pc_next 更新。
//==========================================================
`timescale 1ns / 1ps

module pc (
    input  wire        clk,
    input  wire        rst_n,
    input  wire [31:0] pc_next,
    output reg  [31:0] pc
);

    // 异步低有效复位：rst_n 一拉低立刻回 0，不等时钟沿
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            pc <= 32'd0;
        end else begin
            pc <= pc_next;
        end
    end

endmodule
