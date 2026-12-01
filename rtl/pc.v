//==========================================================
// 文件名  : pc.v
// 模块名  : pc
// 功能    : 程序计数器（空壳，骨架阶段恒输出 0）
// 作者    : 待填（1 文件 1 owner，见 README 第 11 节）
// 日期    : 2026-12-01
// 接口版本: v1.0（docs/interface.md §2.1）
// 说明    : 端口已冻结，填肉时不许改端口行。
//==========================================================
`timescale 1ns / 1ps

module pc (
    input  wire        clk,
    input  wire        rst_n,
    input  wire [31:0] pc_next,
    output reg  [31:0] pc
);

    // 空壳占位：恒 0。
    // 这里用 initial 而不是 always @(*)：敏感列表为空时 always @(*) 永不触发，
    // 仿真会一直是 X，冒烟测试就分不清「没实现」和「接错线」了。
    initial begin
        pc = 32'd0;
    end

    // TODO(owner)：换成异步低有效复位 + 每个 posedge clk 装 pc_next。
    // 填肉时把上面整段 initial 删掉。

endmodule
