//==========================================================
// 文件名  : alu.v
// 模块名  : alu
// 功能    : 32 位算术逻辑单元（空壳，骨架阶段恒输出 0）
// 作者    : 待填（1 文件 1 owner）
// 日期    : 2026-12-01
// 接口版本: v1.0（docs/interface.md §2.6）
// 说明    : alu_op 编码见 interface.md §3.2：000 加 / 001 减 / 010 与 / 011 或。
//==========================================================
`timescale 1ns / 1ps

module alu (
    input  wire [31:0] a,
    input  wire [31:0] b,
    input  wire [2:0]  alu_op,
    output reg  [31:0] y
);

    // 空壳占位：恒 0
    initial begin
        y = 32'd0;
    end

    // TODO(owner)：always @(*) + case，必须有 default 分支，否则推断出锁存器。
    // 分支/跳转的目标地址、sw 的存储地址也要走这里（alu_op=000），所以减法之外别乱改加法。

endmodule
