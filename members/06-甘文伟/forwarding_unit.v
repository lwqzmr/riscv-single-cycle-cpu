//==========================================================
// 文件名  : forwarding_unit.v
// 模块名  : forwarding_unit
// 功能    : 5 级流水线 EX 级数据前递控制（EX/MEM 优先于 MEM/WB）
// 作者    : 06 甘文伟
// 日期    : 2026-12-26
// 接口版本: pipeline_interface.md v1.0 (§1.5)
// 说明    : 2'b00 = 不前递（取 ID/EX）
//           2'b10 = 从 EX/MEM 前递（高优先，mem_rd != 0 且非 Load）
//           2'b01 = 从 MEM/WB 前递（wb_rd != 0，含 Load 写回结果）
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

    localparam [1:0] FWD_NONE   = 2'b00;
    localparam [1:0] FWD_MEM_WB = 2'b01;
    localparam [1:0] FWD_EX_MEM = 2'b10;
    localparam [1:0] WB_MEM     = 2'b01;

    // 仅当写使能有效、目标寄存器非 x0、且 EX/MEM 级非 Load（mem_wb_sel != 2'b01）时允许 EX/MEM 前递
    wire ex_mem_valid = mem_reg_we && (mem_rd != 5'd0) && (mem_wb_sel != WB_MEM);
    wire mem_wb_valid = wb_reg_we  && (wb_rd  != 5'd0);

    // 纯组合逻辑：所有分支均显式赋值，避免推断锁存器
    always @(*) begin
        if (ex_mem_valid && (mem_rd == ex_rs1)) begin
            fwd_a = FWD_EX_MEM;
        end else if (mem_wb_valid && (wb_rd == ex_rs1)) begin
            fwd_a = FWD_MEM_WB;
        end else begin
            fwd_a = FWD_NONE;
        end

        if (ex_mem_valid && (mem_rd == ex_rs2)) begin
            fwd_b = FWD_EX_MEM;
        end else if (mem_wb_valid && (wb_rd == ex_rs2)) begin
            fwd_b = FWD_MEM_WB;
        end else begin
            fwd_b = FWD_NONE;
        end
    end

endmodule
