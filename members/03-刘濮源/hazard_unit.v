//==========================================================
// 文件名  : hazard_unit.v
// 模块名  : hazard_unit
// 功能    : 5 级流水线冒险检测 —— Load-Use 1 拍停顿 + 跳转/停机冲刷
// 作者    : 刘濮源（03）
// 日期    : 2026-12-27
// 接口版本: v1.0（pipeline/docs/pipeline_interface.md §1.6，端口逐字照抄）
// 说明    : 纯组合逻辑，无时钟、无复位。
//           按 4 档优先级编码：停机 > 跳转 > Load-Use > 正常推进。
//           用 if / else if 链把优先级写在脸上，每个输出在所有分支都有
//           默认赋值，不会推断锁存器。
//==========================================================
`timescale 1ns / 1ps

module hazard_unit (
    input  wire       ex_is_load,
    input  wire [4:0] ex_rd,
    input  wire [4:0] id_rs1,
    input  wire [4:0] id_rs2,
    input  wire       id_uses_rs1,
    input  wire       id_uses_rs2,
    input  wire       ex_redirect,
    input  wire       ex_halt,
    input  wire       halted_reg,
    output wire       pc_stall,
    output wire       if_id_stall,
    output wire       if_id_flush,
    output wire       id_ex_flush
);

    // ---------- 1. Load-Use 依赖检测 ----------
    // id_uses_rsX 是掩码：ID 级这条指令不读该端口时，即便寄存器编号
    // 碰巧相等也不算依赖（防假停顿）。
    wire rs1_dep = id_uses_rs1 && (ex_rd == id_rs1);
    wire rs2_dep = id_uses_rs2 && (ex_rd == id_rs2);

    // x0 恒为 0，永远不构成数据依赖，所以 ex_rd 必须非 0。
    wire load_use = ex_is_load && (ex_rd != 5'd0) && (rs1_dep || rs2_dep);

    // ---------- 2. 取指侧停机条件 ----------
    // ex_halt：EX 级刚判出 ecall/ebreak；halted_reg：之前已停机
    wire stop_fetch = ex_halt || halted_reg;

    // ---------- 3. 优先级编码：停机 > 跳转 > Load-Use > 正常 ----------
    reg r_pc_stall;
    reg r_if_id_stall;
    reg r_if_id_flush;
    reg r_id_ex_flush;

    always @(*) begin
        // 默认：正常推进，四个控制信号全为 0
        r_pc_stall    = 1'b0;
        r_if_id_stall = 1'b0;
        r_if_id_flush = 1'b0;
        r_id_ex_flush = 1'b0;

        if (stop_fetch) begin
            // 停机：PC 冻结；IF/ID 与 ID/EX 都冲刷成气泡
            r_pc_stall    = 1'b1;
            r_if_id_flush = 1'b1;
            r_id_ex_flush = 1'b1;
        end else if (ex_redirect) begin
            // 跳转/分支命中：PC 必须装跳转目标（不能冻），
            // 把错误路径上的 IF/ID 与 ID/EX 冲掉
            r_if_id_flush = 1'b1;
            r_id_ex_flush = 1'b1;
        end else if (load_use) begin
            // Load-Use：PC 与 IF/ID 冻一拍，ID/EX 插气泡
            r_pc_stall    = 1'b1;
            r_if_id_stall = 1'b1;
            r_id_ex_flush = 1'b1;
        end else begin
            // 正常推进：保持默认全 0
        end
    end

    assign pc_stall    = r_pc_stall;
    assign if_id_stall = r_if_id_stall;
    assign if_id_flush = r_if_id_flush;
    assign id_ex_flush = r_id_ex_flush;

endmodule
