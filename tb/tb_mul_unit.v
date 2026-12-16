`timescale 1ns / 1ps

module tb_mul_unit;
    reg  [31:0] a, b;
    reg  [2:0]  mul_op;
    wire [31:0] y;
    integer     errors;

    mul_unit u_dut (
        .a      (a),
        .b      (b),
        .mul_op (mul_op),
        .y      (y)
    );

    task chk;
        input [2:0]   op;
        input [31:0]  ia, ib, exp;
        input [127:0] tag;
        begin
            mul_op = op; a = ia; b = ib; #1;
            if (y !== exp) begin
                $display("FAIL [%0s]: y=0x%08h exp=0x%08h", tag, y, exp);
                errors = errors + 1;
            end
        end
    endtask

    initial begin
        errors = 0;
        // mul (low 32)
        chk(3'b000, 32'd7,          32'd6,          32'd42,         "mul_pos");
        chk(3'b000, 32'hFFFF_FFFD,  32'd5,          32'hFFFF_FFF1,  "mul_neg"); // -3 * 5 = -15
        // mulh (signed x signed, high 32)
        chk(3'b001, 32'h8000_0000,  32'h8000_0000,  32'h4000_0000,  "mulh_min_min");
        chk(3'b001, 32'hFFFF_FFFF,  32'hFFFF_FFFF,  32'h0000_0000,  "mulh_m1_m1");
        chk(3'b001, 32'hFFFF_FFFF,  32'd2,          32'hFFFF_FFFF,  "mulh_m1_2");
        // mulhsu (signed x unsigned, high 32): (-1) * 0xFFFFFFFF = -0xFFFFFFFF -> high=0xFFFFFFFF
        chk(3'b010, 32'hFFFF_FFFF,  32'hFFFF_FFFF,  32'hFFFF_FFFF,  "mulhsu_m1_umax");
        // mulhu (unsigned x unsigned, high 32): (2^32-1)*(2^32-1) = 2^64 - 2*2^32 + 1 -> high=0xFFFFFFFE
        chk(3'b011, 32'hFFFF_FFFF,  32'hFFFF_FFFF,  32'hFFFF_FFFE,  "mulhu_umax");
        // div / rem (signed + 边界)
        chk(3'b100, 32'hFFFF_FFEC,  32'd3,          32'hFFFF_FFFA,  "div_neg20_3"); // -20 / 3 = -6
        chk(3'b100, 32'd123,        32'd0,          32'hFFFF_FFFF,  "div_by_zero");
        chk(3'b100, 32'h8000_0000,  32'hFFFF_FFFF,  32'h8000_0000,  "div_overflow");
        chk(3'b110, 32'hFFFF_FFEC,  32'd3,          32'hFFFF_FFFE,  "rem_neg20_3"); // -20 % 3 = -2
        chk(3'b110, 32'd123,        32'd0,          32'd123,        "rem_by_zero");
        chk(3'b110, 32'h8000_0000,  32'hFFFF_FFFF,  32'd0,          "rem_overflow");
        // divu / remu (unsigned + 除 0)
        chk(3'b101, 32'hFFFF_FFFE,  32'd2,          32'h7FFF_FFFF,  "divu_umax");
        chk(3'b101, 32'd99,         32'd0,          32'hFFFF_FFFF,  "divu_by_zero");
        chk(3'b111, 32'hFFFF_FFFF,  32'd2,          32'd1,          "remu_umax");
        chk(3'b111, 32'd99,         32'd0,          32'd99,         "remu_by_zero");

        if (errors == 0)
            $display("=== tb_mul_unit PASS: 0 error ===");
        else
            $display("=== tb_mul_unit FAIL: %0d error ===", errors);
        $finish;
    end
endmodule
