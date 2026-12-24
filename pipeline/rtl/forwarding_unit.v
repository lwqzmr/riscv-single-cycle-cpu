//==========================================================
// 文件名  : forwarding_unit.v
// 模块名  : forwarding_unit
// 功能    : EX 级数据前递控制（EX/MEM -> EX 优先于 MEM/WB -> EX，含 x0 保护）
// 编码    : 2'b00 = 不前递（取 ID/EX）
//           2'b10 = 从 EX/MEM 前递（新一级结果：ALU / MUL / PC+4）
//           2'b01 = 从 MEM/WB 前递（写回值：含 Load 读出结果）
//==========================================================
`timescale 1ns / 1ps

module forwarding_unit (
    input  wire [4:0] ex_rs1,
    input  wire [4:0] ex_rs2,
    input  wire       mem_reg_we,
    input  wire [1:0] mem_wb_sel,
    input  wire [4:0] mem_rd,
    input  wire       wb_reg_we,
    input  wire [4:0] wb_rd,
    output reg  [1:0] fwd_a,
    output reg  [1:0] fwd_b
);

    // Load 在 MEM 级还未进 MEM/WB，应由 hazard_unit 停顿 1 拍后走 MEM/WB 前递
    wire mem_can_fwd = mem_reg_we && (mem_rd != 5'd0) && (mem_wb_sel != 2'b01);
    wire wb_can_fwd  = wb_reg_we  && (wb_rd  != 5'd0);

    always @(*) begin
        if (mem_can_fwd && (mem_rd == ex_rs1))
            fwd_a = 2'b10;
        else if (wb_can_fwd && (wb_rd == ex_rs1))
            fwd_a = 2'b01;
        else
            fwd_a = 2'b00;

        if (mem_can_fwd && (mem_rd == ex_rs2))
            fwd_b = 2'b10;
        else if (wb_can_fwd && (wb_rd == ex_rs2))
            fwd_b = 2'b01;
        else
            fwd_b = 2'b00;
    end

endmodule
