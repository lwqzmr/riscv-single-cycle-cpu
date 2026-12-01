//==========================================================
// 文件名  : dmem.v
// 模块名  : dmem
// 功能    : 数据存储器（空壳，骨架阶段读数据恒 0）
// 作者    : 待填（1 文件 1 owner）
// 日期    : 2026-12-01
// 接口版本: v1.0（docs/interface.md §2.8）
// 说明    : 组合读、posedge clk 写且判 mem_we，下标 addr[7:2]，见 docs/research_notes.md 表 6。
//==========================================================
`timescale 1ns / 1ps

module dmem (
    input  wire        clk,
    input  wire        mem_we,
    input  wire [31:0] addr,
    input  wire [31:0] wdata,
    output wire [31:0] rdata
);

    // 空壳占位：读数据恒 0
    assign rdata = 32'd0;

    // TODO(owner)：64 字 x 32 位，组合读 mem[addr[7:2]]；写用 posedge clk，且必须 if (mem_we)。
    // 写不判使能的话，每条指令都会往内存里写垃圾。

endmodule
