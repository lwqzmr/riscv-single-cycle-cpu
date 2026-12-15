`timescale 1ns / 1ps

module tb_alu;
    reg  [31:0] a, b;
    reg  [3:0]  alu_op;
    wire [31:0] y;
    integer     errors;

    alu u_dut (
        .a      (a),
        .b      (b),
        .alu_op (alu_op),
        .y      (y)
    );

    task check;
        input [3:0]   op;
        input [31:0]  ia, ib, exp;
        input [127:0] tag;
        begin
            alu_op = op; a = ia; b = ib; #1;
            if (y !== exp) begin
                $display("FAIL [%0s]: y=0x%08h exp=0x%08h", tag, y, exp);
                errors = errors + 1;
            end
        end
    endtask

    initial begin
        errors = 0;
        check(4'b0000, 32'h0000_0005, 32'h0000_0003, 32'h0000_0008, "ADD");
        check(4'b0000, 32'hFFFF_FFFF, 32'h0000_0001, 32'h0000_0000, "ADD_wrap");
        check(4'b0001, 32'h0000_0003, 32'h0000_0005, 32'hFFFF_FFFE, "SUB_neg");
        check(4'b0010, 32'hF0F0_0F0F, 32'h0FF0_FF00, 32'h00F0_0F00, "AND");
        check(4'b0011, 32'hF0F0_0F0F, 32'h0FF0_FF00, 32'hFFF0_FF0F, "OR");
        check(4'b0100, 32'hAAAA_5555, 32'hFFFF_0000, 32'h5555_5555, "XOR");
        check(4'b0101, 32'h0000_0001, 32'h0000_0004, 32'h0000_0010, "SLL_4");
        check(4'b0101, 32'h0000_0001, 32'h0000_0024, 32'h0000_0010, "SLL_mask5");
        check(4'b0110, 32'h8000_0000, 32'h0000_0004, 32'h0800_0000, "SRL_neg");
        check(4'b0111, 32'h8000_0000, 32'h0000_0004, 32'hF800_0000, "SRA_neg");
        check(4'b0111, 32'h4000_0000, 32'h0000_0004, 32'h0400_0000, "SRA_pos");
        check(4'b1000, 32'hFFFF_FFFF, 32'h0000_0001, 32'h0000_0001, "SLT_neg_lt_pos");
        check(4'b1000, 32'h0000_0001, 32'hFFFF_FFFF, 32'h0000_0000, "SLT_pos_gt_neg");
        check(4'b1001, 32'hFFFF_FFFF, 32'h0000_0001, 32'h0000_0000, "SLTU_max_gt_1");
        check(4'b1001, 32'h0000_0001, 32'hFFFF_FFFF, 32'h0000_0001, "SLTU_1_lt_max");
        check(4'b1111, 32'h1234_5678, 32'h8765_4321, 32'h0000_0000, "illegal_op");

        if (errors == 0)
            $display("=== tb_alu PASS: 0 error ===");
        else
            $display("=== tb_alu FAIL: %0d error ===", errors);
        $finish;
    end
endmodule
