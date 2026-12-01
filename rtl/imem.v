//==========================================================
// 文件名  : imem.v
// 模块名  : imem
// 功能    : 指令存储器（空壳，骨架阶段恒输出 0）
// 作者    : 待填（1 文件 1 owner）
// 日期    : 2026-12-01
// 接口版本: v1.0（docs/interface.md §2.2）
// 说明    : addr 是字节地址，内部必须取 addr[7:2]，见 docs/research_notes.md 表 6。
//==========================================================
`timescale 1ns / 1ps

module imem (
    input  wire [31:0] addr,
    output wire [31:0] instr
);

    // 空壳占位：恒 0（等价于全 0 的 NOP 存储器）
    assign instr = 32'd0;

    // TODO(owner)：64 字 x 32 位 ROM，组合读，下标 addr[7:2]。
    // 用 $readmemh 加载 prog/*.hex 时传绝对路径；读不到文件 Vivado 会静默全填 0，不报错。

endmodule
