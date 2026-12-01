//==========================================================
// 文件名  : regfile.v
// 模块名  : regfile
// 功能    : 32 x 32 位寄存器堆，两路组合读、一路时序写
// 作者    : 员工四（独立全流程）
// 日期    : 2026-12-01
// 接口版本: v1.0（docs/interface.md §2.5）
// 说明    : x0 双保护：读 rs==0 返回 0；写 rd==0 直接丢弃。
//           两处缺一不可：只保护读，x0 会被写脏；只保护写，读侧仍是未知。
//==========================================================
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

    reg [31:0] regs [0:31];

    integer i;

    initial begin
        for (i = 0; i < 32; i = i + 1) begin
            regs[i] = 32'd0;
        end
    end

    // 读：组合，rs==0 直接给 0
    assign rs1_data = (rs1 == 5'd0) ? 32'd0 : regs[rs1];
    assign rs2_data = (rs2 == 5'd0) ? 32'd0 : regs[rs2];

    // 写：上升沿，rd==0 丢弃
    always @(posedge clk) begin
        if (reg_we && (rd != 5'd0)) begin
            regs[rd] <= wdata;
        end
    end

endmodule
