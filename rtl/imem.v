//==========================================================
// 文件名  : imem.v
// 模块名  : imem
// 功能    : 256 字 x 32 位指令存储器（ROM），组合读，越界返回 nop
// 日期    : 2026-12-15
// 接口版本: v2.0（docs/interface.md §2.2）
//==========================================================
`timescale 1ns / 1ps

module imem (
    input  wire [31:0] addr,
    output wire [31:0] instr
);

    localparam [31:0] NOP = 32'h0000_0013;

    reg [31:0] mem [0:255];

    integer i;

    initial begin
        for (i = 0; i < 256; i = i + 1) begin
            mem[i] = NOP;
        end
    end

    // 组合读：超出 256 字（1024 B）区间返回 nop，避免地址回卷
    assign instr = (addr[31:10] != 22'd0) ? NOP : mem[addr[9:2]];

endmodule
