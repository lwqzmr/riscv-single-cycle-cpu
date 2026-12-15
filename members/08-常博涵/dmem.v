//==========================================================
// 文件名  : dmem.v
// 模块名  : dmem
// 功能    : 64 字 x 32 位数据存储器（RAM），组合读、上升沿写
// 作者    : 常博涵（08 号）
// 整理    : 冉心定（集成）2026-12-14 —— 见本目录 说明.md
// 接口版本: v1.0（docs/interface.md §2.8）
// 说明    : 字节地址 -> 字下标取 addr[7:2]；写必须判 mem_we。
//
//           容量按契约固定 64 字（256 B）。扩到 1024 字属于接口变更，
//           要先改 docs/interface.md 并通知全组，不能在个人版本里单方面改。
//
//           initial 清零块必须保留：仿真器里未赋值的 reg 数组是 X，
//           X 会一路传播，整机测试中"没写过的内存单元"会被判失败。
//==========================================================
`timescale 1ns / 1ps

module dmem (
    input  wire        clk,
    input  wire        mem_we,
    input  wire [31:0] addr,
    input  wire [31:0] wdata,
    output wire [31:0] rdata
);

    reg [31:0] mem [0:63];
    integer i;

    initial begin
        for (i = 0; i < 64; i = i + 1) begin
            mem[i] = 32'd0;
        end
    end

    // 组合读：地址一拍内出结果，不能加时钟
    assign rdata = mem[addr[7:2]];

    // 时序写：只在时钟上升沿且写使能为 1 时写
    always @(posedge clk) begin
        if (mem_we) begin
            mem[addr[7:2]] <= wdata;
        end
    end

endmodule
