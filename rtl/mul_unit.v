//==========================================================
// 文件名  : mul_unit.v
// 模块名  : mul_unit
// 功能    : RV32M 乘除法扩展单元（mul/mulh/mulhsu/mulhu/div/divu/rem/remu）
// 日期    : 2026-12-16
// 接口版本: v2.1（docs/interface.md §2.10）
//==========================================================
`timescale 1ns / 1ps

module mul_unit (
    input  wire [31:0] a,
    input  wire [31:0] b,
    input  wire [2:0]  mul_op,
    output reg  [31:0] y
);

    localparam [2:0] M_MUL    = 3'b000;
    localparam [2:0] M_MULH   = 3'b001;
    localparam [2:0] M_MULHSU = 3'b010;
    localparam [2:0] M_MULHU  = 3'b011;
    localparam [2:0] M_DIV    = 3'b100;
    localparam [2:0] M_DIVU   = 3'b101;
    localparam [2:0] M_REM    = 3'b110;
    localparam [2:0] M_REMU   = 3'b111;

    wire signed [63:0] sa = {{32{a[31]}}, a};
    wire signed [63:0] sb = {{32{b[31]}}, b};
    wire        [63:0] ua = {32'd0, a};
    wire        [63:0] ub = {32'd0, b};

    wire signed [63:0] prod_ss = sa * sb;
    wire signed [63:0] prod_su = sa * $signed(ub);
    wire        [63:0] prod_uu = ua * ub;

    always @(*) begin
        case (mul_op)
            M_MUL   : y = prod_uu[31:0];
            M_MULH  : y = prod_ss[63:32];
            M_MULHSU: y = prod_su[63:32];
            M_MULHU : y = prod_uu[63:32];
            M_DIV   : begin
                if (b == 32'd0)
                    y = 32'hFFFF_FFFF;                          // RISC-V 规范：除 0 返回 -1
                else if (a == 32'h8000_0000 && b == 32'hFFFF_FFFF)
                    y = 32'h8000_0000;                          // RISC-V 规范：-2^31 / -1 溢出返回 -2^31
                else
                    y = $signed(a) / $signed(b);
            end
            M_DIVU  : begin
                if (b == 32'd0)
                    y = 32'hFFFF_FFFF;
                else
                    y = a / b;
            end
            M_REM   : begin
                if (b == 32'd0)
                    y = a;                                      // RISC-V 规范：除 0 余数为被除数
                else if (a == 32'h8000_0000 && b == 32'hFFFF_FFFF)
                    y = 32'd0;
                else
                    y = $signed(a) % $signed(b);
            end
            M_REMU  : begin
                if (b == 32'd0)
                    y = a;
                else
                    y = a % b;
            end
            default : y = 32'd0;
        endcase
    end

endmodule
