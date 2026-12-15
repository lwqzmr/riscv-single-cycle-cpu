`timescale 1ns / 1ps

module tb_branch_unit;
    reg  [31:0] a, b;
    reg  [2:0]  branch_op;
    wire        taken;
    integer     errors;

    branch_unit u_dut (
        .a         (a),
        .b         (b),
        .branch_op (branch_op),
        .taken     (taken)
    );

    task check;
        input [2:0]   op;
        input [31:0]  ia, ib;
        input         exp;
        input [127:0] tag;
        begin
            branch_op = op; a = ia; b = ib; #1;
            if (taken !== exp) begin
                $display("FAIL [%0s]: taken=%b exp=%b", tag, taken, exp);
                errors = errors + 1;
            end
        end
    endtask

    initial begin
        errors = 0;
        check(3'b000, 32'd5, 32'd5, 1'b0, "NONE");
        check(3'b001, 32'd5, 32'd5, 1'b1, "BEQ_T");
        check(3'b001, 32'd5, 32'd6, 1'b0, "BEQ_F");
        check(3'b010, 32'd5, 32'd6, 1'b1, "BNE_T");
        check(3'b010, 32'd5, 32'd5, 1'b0, "BNE_F");
        // 有符号 -1 (0xFFFFFFFF) vs +1 (0x00000001)
        check(3'b011, 32'hFFFF_FFFF, 32'h0000_0001, 1'b1, "BLT_T");
        check(3'b011, 32'h0000_0001, 32'hFFFF_FFFF, 1'b0, "BLT_F");
        check(3'b100, 32'h0000_0001, 32'hFFFF_FFFF, 1'b1, "BGE_T");
        check(3'b100, 32'hFFFF_FFFF, 32'hFFFF_FFFF, 1'b1, "BGE_EQ");
        check(3'b100, 32'hFFFF_FFFF, 32'h0000_0001, 1'b0, "BGE_F");
        // 无符号 0xFFFFFFFF > 1
        check(3'b101, 32'hFFFF_FFFF, 32'h0000_0001, 1'b0, "BLTU_F");
        check(3'b101, 32'h0000_0001, 32'hFFFF_FFFF, 1'b1, "BLTU_T");
        check(3'b110, 32'hFFFF_FFFF, 32'h0000_0001, 1'b1, "BGEU_T");
        check(3'b110, 32'h0000_0001, 32'hFFFF_FFFF, 1'b0, "BGEU_F");
        check(3'b111, 32'd0, 32'd0, 1'b0, "illegal_op");

        if (errors == 0)
            $display("=== tb_branch_unit PASS: 0 error ===");
        else
            $display("=== tb_branch_unit FAIL: %0d error ===", errors);
        $finish;
    end
endmodule
