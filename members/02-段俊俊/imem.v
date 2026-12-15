//==========================================================
// 文件名  : imem.v
// 模块名  : imem
// 功能    : 64 字 x 32 位指令存储器（ROM），组合读
// 作者    : 段俊俊
// 接口版本: v1.0（docs/interface.md §2.2）
// 说明    : 1. 字节地址 -> 字下标取 addr[7:2]；64 字 = 256 B
//           2. 上电全部预填 nop，模块内部自加载 hex，无需 tb 层次引用
//           3. 地址越界（>=256B）时固定返回 nop，不会循环读内存
//==========================================================
`timescale 1ns / 1ps
module imem (
    input  wire [31:0] addr,
    output wire [31:0] instr
);
    reg [31:0] mem [0:63];
    integer i;

    localparam NOP = 32'h0000_0013;

    initial begin
        // 所有单元先填nop，保证未加载/越界不会出未知值X
        for (i = 0; i < 64; i = i + 1) begin
            mem[i] = NOP;
        end
        // 模块自加载hex，去掉testbench的层次引用
        // 文件不存在时保持全nop，不会中断仿真
        $readmemh("prog/w2_add_sw.hex", mem, 0, 4);
    end

    // 组合读：越界地址直接返回nop，合法地址读内存
    assign instr = (addr[31:8] != 24'd0) ? NOP : mem[addr[7:2]];

endmodule
