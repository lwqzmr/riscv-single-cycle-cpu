//==========================================================
// 文件名  : pipe_ex_mem.v
// 模块名  : pipe_ex_mem
// 功能    : 5 级流水线的 EX/MEM 段寄存器（第三轮作业重写版，04 李智鹏）
// 作者    : 李智鹏（04）
// 日期    : 2026-12-24
// 接口版本: pipeline/docs/pipeline_interface.md v1.0 §1.3（端口逐字一致）
// 说明    : 放在 members/04-李智鹏/，不参与 pipeline/rtl/ 编译。
//           按契约端口从零重写；位宽/方向/顺序与 §1.3 一字不差。
//----------------------------------------------------------
// 这一级寄存器做什么
// ------------------
//   把 EX 级算完的结果 + 随路控制信号，在时钟上升沿整体搬到 MEM 级；
//   中间不允许组合穿透 —— MEM 级整个周期只能看见"上一拍 EX 的结果"。
//
//   11 个输入里，clk/rst_n 之外是 9 路随路数据/控制：
//     ex_pc / ex_alu_y / ex_fwd_val / ex_rs2_fwd / ex_rd /
//     ex_reg_we / ex_mem_we / ex_wb_sel / ex_mem_op / ex_halt
//   对应 10 个输出：多出来的是 ex_rs2_fwd 改名为 mem_wdata（它进 MEM 级
//   就是 store 的写数据），其余同名换前缀 ex_→mem_。
//
// 为什么要有 ex_fwd_val 这一路（第三轮必答题之一）
// ------------------------------------------------
//   ALU 运算结果（alu_y）、RV32M 乘法结果（mul_y）、jal/jalr 的返回地址
//   （pc+4）三者在 EX 级就已经确定，且都可能是"下一条指令要前递的值"。
//   如果 EX/MEM 只存 alu_y，那么乘法和跳转链接就没法从 EX/MEM 前递，
//   只能多等 WB 级（多一拍）或者再各加一路通道。
//   所以 EX 级先把三者按 wb_sel 归并成唯一一根 ex_fwd_val 再进本寄存器，
//   前递单元只需要认 mem_fwd_val 一路 → EX 级就能拿到任意类型结果。
//
// 复位约定：rst_n 低有效、异步；复位时 10 路输出全部清 0（插气泡），
//           此时 mem_reg_we/mem_mem_we/mem_halt 皆 0，后级不会误写、误停。
//==========================================================
`timescale 1ns / 1ps

module pipe_ex_mem (
    input  wire        clk,
    input  wire        rst_n,
    input  wire [31:0] ex_pc,
    input  wire [31:0] ex_alu_y,
    input  wire [31:0] ex_fwd_val,
    input  wire [31:0] ex_rs2_fwd,
    input  wire [4:0]  ex_rd,
    input  wire        ex_reg_we,
    input  wire        ex_mem_we,
    input  wire [1:0]  ex_wb_sel,
    input  wire [2:0]  ex_mem_op,
    input  wire        ex_halt,
    output reg  [31:0] mem_pc,
    output reg  [31:0] mem_alu_y,
    output reg  [31:0] mem_fwd_val,
    output reg  [31:0] mem_wdata,
    output reg  [4:0]  mem_rd,
    output reg         mem_reg_we,
    output reg         mem_mem_we,
    output reg  [1:0]  mem_wb_sel,
    output reg  [2:0]  mem_mem_op,
    output reg         mem_halt
);

    // 异步低有效复位：negedge rst_n 立刻清零，不等时钟
    // 正常拍：posedge clk 整体锁存，一个 always 块里 10 路一起搬运，
    //         不拆成多个块，保证同一拍进、同一拍出（不会出现某一路早一拍）
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            mem_pc     <= 32'd0;
            mem_alu_y  <= 32'd0;
            mem_fwd_val<= 32'd0;
            mem_wdata  <= 32'd0;
            mem_rd     <= 5'd0;
            mem_reg_we <= 1'b0;
            mem_mem_we <= 1'b0;
            mem_wb_sel <= 2'b00;
            mem_mem_op <= 3'b000;
            mem_halt   <= 1'b0;
        end else begin
            mem_pc     <= ex_pc;
            mem_alu_y  <= ex_alu_y;
            mem_fwd_val<= ex_fwd_val;
            mem_wdata  <= ex_rs2_fwd;   // 换名：EX 级 rs2 前递值 → MEM 级写数据
            mem_rd     <= ex_rd;
            mem_reg_we <= ex_reg_we;
            mem_mem_we <= ex_mem_we;
            mem_wb_sel <= ex_wb_sel;
            mem_mem_op <= ex_mem_op;
            mem_halt   <= ex_halt;
        end
    end

endmodule
