//==========================================================
// 文件名  : dmem.v
// 模块名  : dmem
// 功能    : 64 字 x 32 位数据存储器（RAM），组合读、上升沿写
// 作者    : 员工四（独立全流程）
// 日期    : 2026-12-01
// 接口版本: v1.0（docs/interface.md §2.8）
// 说明    : 字节地址 -> 字下标取 addr[7:2]；写必须判 mem_we，
//           否则每条指令都会往内存写垃圾。读是组合的，不能加时钟。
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

    // 组合读
    assign rdata = mem[addr[7:2]];

    // 时序写：只在时钟上升沿且写使能为 1 时写
    always @(posedge clk) begin
        if (mem_we) begin
            mem[addr[7:2]] <= wdata;
        end
    end

endmodule
