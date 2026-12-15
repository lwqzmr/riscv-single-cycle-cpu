`timescale 1ns / 1ps

module tb_imm_gen;
    reg  [31:0] instr;
    reg  [2:0]  imm_sel;
    wire [31:0] imm;
    integer     errors;

    imm_gen u_dut (
        .instr   (instr),
        .imm_sel (imm_sel),
        .imm     (imm)
    );

    task check;
        input [31:0] i_in;
        input [2:0]  s_in;
        input [31:0] exp;
        input [127:0] tag;
        begin
            instr   = i_in;
            imm_sel = s_in;
            #1;
            if (imm !== exp) begin
                $display("FAIL [%0s]: imm=0x%08h exp=0x%08h", tag, imm, exp);
                errors = errors + 1;
            end
        end
    endtask

    initial begin
        errors = 0;
        // I-type
        check(32'h0050_0093, 3'b000, 32'h0000_0005, "I_pos5");
        check(32'hFFF0_0293, 3'b000, 32'hFFFF_FFFF, "I_neg1");
        // S-type
        check(32'h0030_2223, 3'b001, 32'h0000_0004, "S_pos4");
        check(32'hFE30_2E23, 3'b001, 32'hFFFF_FFFC, "S_neg4");
        // B-type
        check(32'hFE31_1CE3, 3'b010, 32'hFFFF_FFF8, "B_neg8");
        check(32'h0020_8663, 3'b010, 32'h0000_000C, "B_pos12");
        // J-type
        check(32'h00C0_05EF, 3'b011, 32'h0000_000C, "J_pos12");
        check(32'hFFDFF06F,  3'b011, 32'hFFFF_FFFC, "J_neg4");
        // U-type (lui / auipc, 无符号扩展，低 12 位补 0)
        check(32'h1234_50B7, 3'b100, 32'h1234_5000, "U_pos");
        check(32'h8000_10B7, 3'b100, 32'h8000_1000, "U_msb1");
        check(32'hFFFF_F097, 3'b100, 32'hFFFF_F000, "U_all1");
        // 非法 imm_sel
        check(32'hFFFF_FFFF, 3'b111, 32'h0000_0000, "illegal_sel");

        if (errors == 0)
            $display("=== tb_imm_gen PASS: 0 error ===");
        else
            $display("=== tb_imm_gen FAIL: %0d error ===", errors);
        $finish;
    end
endmodule
