//==========================================================
// 文件名  : regfile.v
// 模块名  : regfile
// 功能    : 32 x 32 寄存器堆（空壳，骨架阶段两路读数据恒 0）
// 作者    : 待填（1 文件 1 owner）
// 日期    : 2026-12-01
// 接口版本: v1.0（docs/interface.md §2.5）
// 说明    : x0 双保护（读 rs==0 返回 0、写 rd==0 忽略）在填肉时一并实现。
//==========================================================
`timescale 1ns / 1ps

module regfile (
    input  wire        clk,
    input  wire        reg_we,
    input  wire [4:0]  rs1,
    input  wire [4:0]  rs2,
    input  wire [4:0]  rd,
    input  wire [31:0] wdata,
    output wire [31:0] rs1_data,
    output wire [31:0] rs2_data
);

    // 空壳占位：两路读数据恒 0
    assign rs1_data = 32'd0;
    assign rs2_data = 32'd0;

    // TODO(owner)：读组合、写时序（posedge clk && reg_we && rd != 0）。
    // 读侧 rs1==0 / rs2==0 直接返回 0，写侧 rd==0 直接丢弃，两处保护缺一不可。

endmodule
