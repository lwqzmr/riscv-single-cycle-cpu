//==========================================================
// 文件名  : pipe_if_id.v
// 模块名  : pipe_if_id
// 功能    : IF/ID 流水段寄存器，支持 stall 保持与 flush 清 nop
// 作者    : 杨佳霖（01）
// 日期    : 2026-12-27
// 接口版本: pipeline_interface v1.0（§1.1 冻结）
// 优先级  : !rst_n > flush > !stall
// 说明    : 按冻结端口契约独立重写；异步复位与 flush 均清为
//           NOP = 32'h0000_0013，并同步清零 id_pc / id_pc_plus4。
//==========================================================
`timescale 1ns / 1ps

module pipe_if_id (
    input  wire        clk,
    input  wire        rst_n,
    input  wire        stall,
    input  wire        flush,
    input  wire [31:0] if_pc,
    input  wire [31:0] if_pc_plus4,
    input  wire [31:0] if_instr,
    output reg  [31:0] id_pc,
    output reg  [31:0] id_pc_plus4,
    output reg  [31:0] id_instr
);

    localparam [31:0] NOP = 32'h0000_0013;

    always @(posedge clk or negedge rst_n) begin
        if (rst_n == 1'b0) begin
            // 异步低有效复位：立即清零并插入 nop
            id_pc       <= 32'd0;
            id_pc_plus4 <= 32'd0;
            id_instr    <= NOP;
        end else if (flush == 1'b1) begin
            // flush 优先级高于 stall：无论 stall 取值，均强清为 nop
            id_pc       <= 32'd0;
            id_pc_plus4 <= 32'd0;
            id_instr    <= NOP;
        end else if (stall == 1'b0) begin
            // 正常推进：上升沿装载 IF 级输入
            id_pc       <= if_pc;
            id_pc_plus4 <= if_pc_plus4;
            id_instr    <= if_instr;
        end
        // stall == 1 且 flush == 0：保持原值不更新
    end

endmodule
