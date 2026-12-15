//==========================================================
// 文件名  : branch_unit.v
// 模块名  : branch_unit
// 功能    : 分支条件比较，输出是否跳转（beq 相等跳、bne 不等跳）
// 作者    : 全森澧（07）
// 日期    : 2026-12-14
// 接口版本: v1.0（docs/interface.md §2.7）
// 说明    : 纯组合逻辑。32 位相等只比较一次，beq 直取、bne 取反，
//           避免同一个比较器被写两遍。操作数含 X/Z 时 taken 传播为 X，
//           这是刻意保留的仿真行为（见 说明.md 差异清单第 1 条）。
//==========================================================
`timescale 1ns / 1ps

module branch_unit (
    input  wire [31:0] a,
    input  wire [31:0] b,
    input  wire [1:0]  branch_op,
    output reg         taken
);

    // 32 位相等只做一次比较。beq 直接用，bne 用它取反。
    // 若在 case 里分别写 (a == b) 和 (a != b)，等于把同一个比较器写了两次，
    // 能不能被工具合并成一份是不确定的；这里把复用写成显式的。
    wire eq = (a == b);

    always @(*) begin
        case (branch_op)
            2'b00:   taken = 1'b0;    // 不分支：本单元不参与
            2'b01:   taken = eq;      // beq：相等则跳
            2'b10:   taken = ~eq;     // bne：不等则跳
            2'b11:   taken = 1'b0;    // 非法编码：给安全值，不跳
            default: taken = 1'b0;    // branch_op 自身含 X/Z 时兜底
        endcase
    end

endmodule
