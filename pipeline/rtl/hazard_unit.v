//==========================================================
// 文件名  : hazard_unit.v
// 模块名  : hazard_unit
// 功能    : 5 级流水线冒险检测与控制（Load-Use 1 拍停顿 + 分支/跳转/停机冲刷）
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

    wire load_use_hit = ex_is_load && (ex_rd != 5'd0) &&
                        ((id_uses_rs1 && (ex_rd == id_rs1)) ||
                         (id_uses_rs2 && (ex_rd == id_rs2)));

    wire stop_fetch = ex_halt || halted_reg;

    // 跳转/停机优先级高于 Load-Use 停顿
    assign pc_stall    = (load_use_hit && !ex_redirect) || stop_fetch;
    assign if_id_stall = load_use_hit && !ex_redirect && !stop_fetch;
    assign if_id_flush = ex_redirect || stop_fetch;
    assign id_ex_flush = load_use_hit || ex_redirect || stop_fetch;

endmodule
