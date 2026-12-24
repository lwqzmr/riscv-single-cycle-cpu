`timescale 1ns / 1ps

module tb_decoder;
    reg  [31:0] instr;
    wire        reg_we, mem_we, alu_b_sel, halt;
    wire [1:0]  wb_sel, alu_a_sel, jump;
    wire [2:0]  imm_sel, branch_op, mem_op, mul_op;
    wire [3:0]  alu_op;
    integer     errors;

    decoder u_dut (
        .instr     (instr),
        .reg_we    (reg_we),
        .mem_we    (mem_we),
        .wb_sel    (wb_sel),
        .imm_sel   (imm_sel),
        .alu_op    (alu_op),
        .alu_a_sel (alu_a_sel),
        .alu_b_sel (alu_b_sel),
        .branch_op (branch_op),
        .jump      (jump),
        .mem_op    (mem_op),
        .mul_op    (mul_op),
        .halt      (halt)
    );

    task chk;
        input [31:0] ins;
        input        e_rwe, e_mwe;
        input [1:0]  e_wb;
        input [2:0]  e_imm;
        input [3:0]  e_alu;
        input [1:0]  e_as;
        input        e_bs;
        input [2:0]  e_br;
        input [1:0]  e_jmp;
        input [2:0]  e_mop;
        input        e_hlt;
        input [127:0] tag;
        begin
            instr = ins; #1;
            if ({reg_we, mem_we, wb_sel, imm_sel, alu_op, alu_a_sel, alu_b_sel, branch_op, jump, mem_op, halt} !==
                {e_rwe,  e_mwe,  e_wb,   e_imm,   e_alu,  e_as,      e_bs,      e_br,      e_jmp, e_mop, e_hlt}) begin
                $display("FAIL [%0s]: rwe=%b mwe=%b wb=%b imm=%b alu=%b as=%b bs=%b br=%b jmp=%b mop=%b hlt=%b",
                         tag, reg_we, mem_we, wb_sel, imm_sel, alu_op, alu_a_sel, alu_b_sel, branch_op, jump, mem_op, halt);
                errors = errors + 1;
            end
        end
    endtask

    initial begin
        errors = 0;
        // R-type (10)
        chk(32'h0020_81B3, 1,0, 2'b00, 3'b000, 4'b0000, 2'b00, 0, 3'b000, 2'b00, 3'b010, 0, "add");
        chk(32'h4020_81B3, 1,0, 2'b00, 3'b000, 4'b0001, 2'b00, 0, 3'b000, 2'b00, 3'b010, 0, "sub");
        chk(32'h0020_91B3, 1,0, 2'b00, 3'b000, 4'b0101, 2'b00, 0, 3'b000, 2'b00, 3'b010, 0, "sll");
        chk(32'h0020_A1B3, 1,0, 2'b00, 3'b000, 4'b1000, 2'b00, 0, 3'b000, 2'b00, 3'b010, 0, "slt");
        chk(32'h0020_B1B3, 1,0, 2'b00, 3'b000, 4'b1001, 2'b00, 0, 3'b000, 2'b00, 3'b010, 0, "sltu");
        chk(32'h0020_C1B3, 1,0, 2'b00, 3'b000, 4'b0100, 2'b00, 0, 3'b000, 2'b00, 3'b010, 0, "xor");
        chk(32'h0020_D1B3, 1,0, 2'b00, 3'b000, 4'b0110, 2'b00, 0, 3'b000, 2'b00, 3'b010, 0, "srl");
        chk(32'h4020_D1B3, 1,0, 2'b00, 3'b000, 4'b0111, 2'b00, 0, 3'b000, 2'b00, 3'b010, 0, "sra");
        chk(32'h0020_E1B3, 1,0, 2'b00, 3'b000, 4'b0011, 2'b00, 0, 3'b000, 2'b00, 3'b010, 0, "or");
        chk(32'h0020_F1B3, 1,0, 2'b00, 3'b000, 4'b0010, 2'b00, 0, 3'b000, 2'b00, 3'b010, 0, "and");
        // I-type ALU (9)
        chk(32'h0050_8193, 1,0, 2'b00, 3'b000, 4'b0000, 2'b00, 1, 3'b000, 2'b00, 3'b010, 0, "addi");
        chk(32'h0050_A193, 1,0, 2'b00, 3'b000, 4'b1000, 2'b00, 1, 3'b000, 2'b00, 3'b010, 0, "slti");
        chk(32'h0050_B193, 1,0, 2'b00, 3'b000, 4'b1001, 2'b00, 1, 3'b000, 2'b00, 3'b010, 0, "sltiu");
        chk(32'h0050_C193, 1,0, 2'b00, 3'b000, 4'b0100, 2'b00, 1, 3'b000, 2'b00, 3'b010, 0, "xori");
        chk(32'h0050_E193, 1,0, 2'b00, 3'b000, 4'b0011, 2'b00, 1, 3'b000, 2'b00, 3'b010, 0, "ori");
        chk(32'h0050_F193, 1,0, 2'b00, 3'b000, 4'b0010, 2'b00, 1, 3'b000, 2'b00, 3'b010, 0, "andi");
        chk(32'h0030_9193, 1,0, 2'b00, 3'b000, 4'b0101, 2'b00, 1, 3'b000, 2'b00, 3'b010, 0, "slli");
        chk(32'h0030_D193, 1,0, 2'b00, 3'b000, 4'b0110, 2'b00, 1, 3'b000, 2'b00, 3'b010, 0, "srli");
        chk(32'h4030_D193, 1,0, 2'b00, 3'b000, 4'b0111, 2'b00, 1, 3'b000, 2'b00, 3'b010, 0, "srai");
        // U-type (2)
        chk(32'h1234_50B7, 1,0, 2'b00, 3'b100, 4'b0000, 2'b10, 1, 3'b000, 2'b00, 3'b010, 0, "lui");
        chk(32'h1234_5097, 1,0, 2'b00, 3'b100, 4'b0000, 2'b01, 1, 3'b000, 2'b00, 3'b010, 0, "auipc");
        // Load (5) & Store (3)
        chk(32'h0000_8183, 1,0, 2'b01, 3'b000, 4'b0000, 2'b00, 1, 3'b000, 2'b00, 3'b000, 0, "lb");
        chk(32'h0000_9183, 1,0, 2'b01, 3'b000, 4'b0000, 2'b00, 1, 3'b000, 2'b00, 3'b001, 0, "lh");
        chk(32'h0000_A183, 1,0, 2'b01, 3'b000, 4'b0000, 2'b00, 1, 3'b000, 2'b00, 3'b010, 0, "lw");
        chk(32'h0000_C183, 1,0, 2'b01, 3'b000, 4'b0000, 2'b00, 1, 3'b000, 2'b00, 3'b100, 0, "lbu");
        chk(32'h0000_D183, 1,0, 2'b01, 3'b000, 4'b0000, 2'b00, 1, 3'b000, 2'b00, 3'b101, 0, "lhu");
        chk(32'h0020_8023, 0,1, 2'b00, 3'b001, 4'b0000, 2'b00, 1, 3'b000, 2'b00, 3'b000, 0, "sb");
        chk(32'h0020_9023, 0,1, 2'b00, 3'b001, 4'b0000, 2'b00, 1, 3'b000, 2'b00, 3'b001, 0, "sh");
        chk(32'h0020_A023, 0,1, 2'b00, 3'b001, 4'b0000, 2'b00, 1, 3'b000, 2'b00, 3'b010, 0, "sw");
        // Branch (6)
        chk(32'h0020_8463, 0,0, 2'b00, 3'b010, 4'b0000, 2'b01, 1, 3'b001, 2'b00, 3'b010, 0, "beq");
        chk(32'h0020_9463, 0,0, 2'b00, 3'b010, 4'b0000, 2'b01, 1, 3'b010, 2'b00, 3'b010, 0, "bne");
        chk(32'h0020_C463, 0,0, 2'b00, 3'b010, 4'b0000, 2'b01, 1, 3'b011, 2'b00, 3'b010, 0, "blt");
        chk(32'h0020_D463, 0,0, 2'b00, 3'b010, 4'b0000, 2'b01, 1, 3'b100, 2'b00, 3'b010, 0, "bge");
        chk(32'h0020_E463, 0,0, 2'b00, 3'b010, 4'b0000, 2'b01, 1, 3'b101, 2'b00, 3'b010, 0, "bltu");
        chk(32'h0020_F463, 0,0, 2'b00, 3'b010, 4'b0000, 2'b01, 1, 3'b110, 2'b00, 3'b010, 0, "bgeu");
        // Jump (2) & System/Fence (3)
        chk(32'h0080_00EF, 1,0, 2'b10, 3'b011, 4'b0000, 2'b01, 1, 3'b000, 2'b01, 3'b010, 0, "jal");
        chk(32'h0040_80E7, 1,0, 2'b10, 3'b000, 4'b0000, 2'b00, 1, 3'b000, 2'b10, 3'b010, 0, "jalr");
        chk(32'h0FF0_000F, 0,0, 2'b00, 3'b000, 4'b0000, 2'b00, 0, 3'b000, 2'b00, 3'b010, 0, "fence");
        chk(32'h0000_0073, 0,0, 2'b00, 3'b000, 4'b0000, 2'b00, 0, 3'b000, 2'b00, 3'b010, 1, "ecall");
        chk(32'h0010_0073, 0,0, 2'b00, 3'b000, 4'b0000, 2'b00, 0, 3'b000, 2'b00, 3'b010, 1, "ebreak");
        // RV32M (8): funct7 = 0000001 -> wb_sel = 2'b11, mul_op = funct3
        chk(32'h0220_81B3, 1,0, 2'b11, 3'b000, 4'b0000, 2'b00, 0, 3'b000, 2'b00, 3'b010, 0, "mul");
        if (mul_op !== 3'b000) begin $display("FAIL [mul_op_mul]"); errors = errors + 1; end
        chk(32'h0220_91B3, 1,0, 2'b11, 3'b000, 4'b0000, 2'b00, 0, 3'b000, 2'b00, 3'b010, 0, "mulh");
        if (mul_op !== 3'b001) begin $display("FAIL [mul_op_mulh]"); errors = errors + 1; end
        chk(32'h0220_A1B3, 1,0, 2'b11, 3'b000, 4'b0000, 2'b00, 0, 3'b000, 2'b00, 3'b010, 0, "mulhsu");
        if (mul_op !== 3'b010) begin $display("FAIL [mul_op_mulhsu]"); errors = errors + 1; end
        chk(32'h0220_B1B3, 1,0, 2'b11, 3'b000, 4'b0000, 2'b00, 0, 3'b000, 2'b00, 3'b010, 0, "mulhu");
        if (mul_op !== 3'b011) begin $display("FAIL [mul_op_mulhu]"); errors = errors + 1; end
        chk(32'h0220_C1B3, 1,0, 2'b11, 3'b000, 4'b0000, 2'b00, 0, 3'b000, 2'b00, 3'b010, 0, "div");
        if (mul_op !== 3'b100) begin $display("FAIL [mul_op_div]"); errors = errors + 1; end
        chk(32'h0220_D1B3, 1,0, 2'b11, 3'b000, 4'b0000, 2'b00, 0, 3'b000, 2'b00, 3'b010, 0, "divu");
        if (mul_op !== 3'b101) begin $display("FAIL [mul_op_divu]"); errors = errors + 1; end
        chk(32'h0220_E1B3, 1,0, 2'b11, 3'b000, 4'b0000, 2'b00, 0, 3'b000, 2'b00, 3'b010, 0, "rem");
        if (mul_op !== 3'b110) begin $display("FAIL [mul_op_rem]"); errors = errors + 1; end
        chk(32'h0220_F1B3, 1,0, 2'b11, 3'b000, 4'b0000, 2'b00, 0, 3'b000, 2'b00, 3'b010, 0, "remu");
        if (mul_op !== 3'b111) begin $display("FAIL [mul_op_remu]"); errors = errors + 1; end
        // Illegal
        chk(32'hFFFF_FFFF, 0,0, 2'b00, 3'b000, 4'b0000, 2'b00, 0, 3'b000, 2'b00, 3'b010, 0, "illegal");

        if (errors == 0)
            $display("=== tb_decoder PASS: 0 error ===");
        else
            $display("=== tb_decoder FAIL: %0d error ===", errors);
        $finish;
    end
endmodule
