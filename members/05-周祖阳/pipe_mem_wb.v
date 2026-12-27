//==========================================================
// 文件名  : pipe_mem_wb.v
// 模块名  : pipe_mem_wb
// 功能    : 5 级流水线的 MEM/WB 段寄存器（第三轮作业独立重写版，05 周祖阳）
// 作者    : 周祖阳（05）
// 日期    : 2026-12-26
// 接口版本: pipeline/docs/pipeline_interface.md v1.0 §1.4（端口逐字一致）
// 说明    : 放在 members/05-周祖阳/，不参与 pipeline/rtl/ 编译。
//           按契约端口从零重写；位宽/方向/顺序与 §1.4 一字不差。
//----------------------------------------------------------
// 这一级寄存器做什么
// ------------------
//   把 MEM 级走完的访存结果 + 随路控制，在时钟上升沿整体搬进 WB 级；
//   拍中输出不随输入变化（无组合穿透），只保持上一拍锁存的值。
//
//   7 个输入里，clk/rst_n 之外是 5 路随路数据/控制：
//     mem_pc / mem_fwd_val / mem_rdata / mem_rd / mem_reg_we / mem_wb_sel / mem_halt
//   对应 7 个同名换前缀的 mem_→wb_ 输出，一一对应，没有改名：
//     mem_pc      → wb_pc       指令地址（报告/停机追踪用）
//     mem_fwd_val → wb_fwd_val  EX 级归并后的统一结果（ALU/MUL/PC+4）
//     mem_rdata   → wb_mem_rdata MEM 级读出的数据（lw/lb/lh/bu/lhu 用）
//     mem_rd      → wb_rd       目的寄存器号
//     mem_reg_we  → wb_reg_we   写回使能（regfile 的写使能就是它）
//     mem_wb_sel  → wb_wb_sel   写回来源选择（01=mem_rdata，其余=fwd_val）
//     mem_halt    → wb_halt     停机标记（沿流水传到最后一级再锁存 halted）
//
// 两条必须保留的并行数据通路（第三轮要点）
// ----------------------------------------
//   1) wb_fwd_val：ALU、RV32M 乘法、jal/jalr 的 PC+4 在 EX 级已归并成这条路，
//      它到 WB 级后仍要送给 EX 级做 MEM/WB→EX 前递（fwd_a/fwd_b = 2'b01），
//      同时也要送给 ID 级做 WB→ID 同拍直通，还要经 wb_wdata 写回 regfile。
//   2) wb_mem_rdata：只有 load 类指令才用它当写回值（wb_sel = 2'b01）。
//   两条路同时锁存，WB 级再用 wb_wb_sel 二选一得到 wb_wdata，故本寄存器
//   不能提前归并，必须把 32 位结果和 32 位读出数据各留一路。
//
// 复位约定：rst_n 低有效、异步；复位时 7 路输出全部清 0（插气泡），
//           此时 wb_reg_we = 0、wb_halt = 0，寄存器堆不会误写、流水不会误停。
//==========================================================
`timescale 1ns / 1ps

module pipe_mem_wb (
    input  wire        clk,
    input  wire        rst_n,
    input  wire [31:0] mem_pc,
    input  wire [31:0] mem_fwd_val,
    input  wire [31:0] mem_rdata,
    input  wire [4:0]  mem_rd,
    input  wire        mem_reg_we,
    input  wire [1:0]  mem_wb_sel,
    input  wire        mem_halt,
    output reg  [31:0] wb_pc,
    output reg  [31:0] wb_fwd_val,
    output reg  [31:0] wb_mem_rdata,
    output reg  [4:0]  wb_rd,
    output reg         wb_reg_we,
    output reg  [1:0]  wb_wb_sel,
    output reg         wb_halt
);

    // 异步低有效复位：negedge rst_n 立即清零，不等时钟沿
    // 正常拍：单个 always 块在 posedge clk 一次锁存 7 路，
    //         保证同一拍进、同一拍出，不会某一路早一拍 / 晚一拍
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            wb_pc        <= 32'd0;
            wb_fwd_val   <= 32'd0;
            wb_mem_rdata <= 32'd0;
            wb_rd        <= 5'd0;
            wb_reg_we    <= 1'b0;
            wb_wb_sel    <= 2'b00;
            wb_halt      <= 1'b0;
        end else begin
            wb_pc        <= mem_pc;
            wb_fwd_val   <= mem_fwd_val;
            wb_mem_rdata <= mem_rdata;
            wb_rd        <= mem_rd;
            wb_reg_we    <= mem_reg_we;
            wb_wb_sel    <= mem_wb_sel;
            wb_halt      <= mem_halt;
        end
    end

endmodule