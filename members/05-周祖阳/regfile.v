// regfile.v  —  32 x 32 位通用寄存器堆（05 周祖阳，独立实现）
//
// 端口严格按 docs/interface.md 2.5 节，逐字保持一致。
// 结构要点：
//   1) 32 个 32 位寄存器，两个读口为组合读，写口在时钟上升沿写入；
//   2) x0 双保护：写入侧拦截 rd == 0，读出侧强制 0；
//   3) 读口相互独立，同一个拍可以读两个不同寄存器。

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

    // 寄存器阵列：regs[0] 固定为 0，不参与写入
    reg [31:0] regs [0:31];

    integer i;

    // 仿真起点清零，避免上电出现 X 态
    initial begin
        for (i = 0; i < 32; i = i + 1) begin
            regs[i] = 32'd0;
        end
    end

    // 写口：只有 reg_we 有效且目标不是 x0 时才写入
    always @(posedge clk) begin
        if (reg_we && (rd != 5'd0)) begin
            regs[rd] <= wdata;
        end
    end

    // 读口：组合读，rs 为 0 时直接给 0（x0 的读出保护）
    assign rs1_data = (rs1 == 5'd0) ? 32'd0 : regs[rs1];
    assign rs2_data = (rs2 == 5'd0) ? 32'd0 : regs[rs2];

endmodule