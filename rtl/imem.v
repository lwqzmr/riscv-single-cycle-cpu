//==========================================================
// 文件名  : imem.v
// 模块名  : imem
// 功能    : 64 字 x 32 位指令存储器（ROM），组合读
// 作者    : 员工四（独立全流程）
// 日期    : 2026-12-01
// 接口版本: v1.0（docs/interface.md §2.2）
// 说明    : 字节地址 -> 字下标取 addr[7:2]；64 字 = 256 B。
//           上电先全部填成 nop（0x00000013），程序由 testbench 用
//           $readmemh 灌进 u_imem.mem（层次引用，见 tb/tb_cpu_top.v）。
//           不在这里写死绝对路径：Vivado 的仿真工作目录是 xsim 子目录，
//           相对路径会静默读不到，绝对路径换台机器就失效。
//==========================================================
`timescale 1ns / 1ps

module imem (
    input  wire [31:0] addr,
    output wire [31:0] instr
);

    reg [31:0] mem [0:63];

    integer i;

    // 未加载的单元填 nop：取指越过程序末尾时不会跑出 X，而是空转
    initial begin
        for (i = 0; i < 64; i = i + 1) begin
            mem[i] = 32'h0000_0013;
        end
    end

    // 组合读：单周期要求同一拍内取到指令
    assign instr = mem[addr[7:2]];

endmodule
