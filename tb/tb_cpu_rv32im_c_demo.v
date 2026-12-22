//==========================================================
// 文件名  : tb_cpu_rv32im_c_demo.v
// 功能    : 模拟 C 程序编译后的标准 RV32IM 机器码在单周期 CPU 上运行
//           等效 C 程序：
//             int poly(int a, int b) { return a * b + a / 3; }
//             int main(void) {
//                 int arr[5] = {9, -3, 7, 1, 5};
//                 // 冒泡排序 -> {-3, 1, 5, 7, 9}
//                 // 调用 poly(arr[4], arr[3]) = poly(9, 7) = 63 + 3 = 66
//                 return poly(arr[4], arr[3]);
//             }
//==========================================================
`timescale 1ns / 1ps

module tb_cpu_rv32im_c_demo;
    reg         clk, rst_n;
    wire [31:0] pc, instr, alu_y, mem_addr, mem_wdata, mem_rdata;
    wire        mem_we;
    integer     errors, cycles, idx;

    cpu_top u_cpu (
        .clk       (clk),
        .rst_n     (rst_n),
        .pc        (pc),
        .instr     (instr),
        .alu_y     (alu_y),
        .mem_we    (mem_we),
        .mem_addr  (mem_addr),
        .mem_wdata (mem_wdata),
        .mem_rdata (mem_rdata)
    );

    initial clk = 1'b0;
    always #5 clk = ~clk;

    function [31:0] enc_r;
        input [6:0] f7; input [4:0] rs2, rs1; input [2:0] f3; input [4:0] rd;
        enc_r = {f7, rs2, rs1, f3, rd, 7'b0110011};
    endfunction

    function [31:0] enc_i;
        input [11:0] imm; input [4:0] rs1; input [2:0] f3; input [4:0] rd; input [6:0] op;
        enc_i = {imm, rs1, f3, rd, op};
    endfunction

    function [31:0] enc_s;
        input [11:0] imm; input [4:0] rs2, rs1; input [2:0] f3;
        enc_s = {imm[11:5], rs2, rs1, f3, imm[4:0], 7'b0100011};
    endfunction

    function [31:0] enc_b;
        input [12:0] imm; input [4:0] rs2, rs1; input [2:0] f3;
        enc_b = {imm[12], imm[10:5], rs2, rs1, f3, imm[4:1], imm[11], 7'b1100011};
    endfunction

    function [31:0] enc_j;
        input [20:0] imm; input [4:0] rd;
        enc_j = {imm[20], imm[10:1], imm[11], imm[19:12], rd, 7'b1101111};
    endfunction

    task chk;
        input [31:0] got, exp;
        input [191:0] tag;
        begin
            if (got !== exp) begin
                $display("FAIL [%0s]: got=0x%08h (%0d) exp=0x%08h (%0d)", tag, got, $signed(got), exp, $signed(exp));
                errors = errors + 1;
            end else begin
                $display("PASS [%0s]: 0x%08h (%0d)", tag, got, $signed(got));
            end
        end
    endtask

    // 寄存器别名（遵循 RISC-V 调用约定 ABI）
    localparam X0=5'd0, RA=5'd1, SP=5'd2;
    localparam A0=5'd10, A1=5'd11;
    localparam T0=5'd5, T1=5'd6, T2=5'd7, T3=5'd28, T4=5'd29, T5=5'd30, T6=5'd31;

    initial begin
        errors = 0;
        idx = 0;

        // ===== _start / main()：初始化栈指针 sp = 0x3FC（dmem 末尾） =====
        u_cpu.u_imem.mem[idx] = enc_i(12'h3FC, X0, 3'b000, SP, 7'b0010011); idx=idx+1; // 0x00: addi sp, x0, 0x3FC
        // 初始化 arr[0..4] = {9, -3, 7, 1, 5} 存放在 dmem[0..4] (地址 0, 4, 8, 12, 16)
        u_cpu.u_imem.mem[idx] = enc_i(12'd9,   X0, 3'b000, T0, 7'b0010011); idx=idx+1; // 0x04
        u_cpu.u_imem.mem[idx] = enc_s(12'd0,   T0, X0, 3'b010);             idx=idx+1; // 0x08: arr[0] = 9
        u_cpu.u_imem.mem[idx] = enc_i(-12'd3,  X0, 3'b000, T0, 7'b0010011); idx=idx+1; // 0x0C
        u_cpu.u_imem.mem[idx] = enc_s(12'd4,   T0, X0, 3'b010);             idx=idx+1; // 0x10: arr[1] = -3
        u_cpu.u_imem.mem[idx] = enc_i(12'd7,   X0, 3'b000, T0, 7'b0010011); idx=idx+1; // 0x14
        u_cpu.u_imem.mem[idx] = enc_s(12'd8,   T0, X0, 3'b010);             idx=idx+1; // 0x18: arr[2] = 7
        u_cpu.u_imem.mem[idx] = enc_i(12'd1,   X0, 3'b000, T0, 7'b0010011); idx=idx+1; // 0x1C
        u_cpu.u_imem.mem[idx] = enc_s(12'd12,  T0, X0, 3'b010);             idx=idx+1; // 0x20: arr[3] = 1
        u_cpu.u_imem.mem[idx] = enc_i(12'd5,   X0, 3'b000, T0, 7'b0010011); idx=idx+1; // 0x24
        u_cpu.u_imem.mem[idx] = enc_s(12'd16,  T0, X0, 3'b010);             idx=idx+1; // 0x28: arr[4] = 5

        // ===== 冒泡排序: for (i=0; i<4; i++) for (j=0; j<4-i; j++) =====
        u_cpu.u_imem.mem[idx] = enc_i(12'd0,   X0, 3'b000, T0, 7'b0010011); idx=idx+1; // 0x2C: i = 0
        u_cpu.u_imem.mem[idx] = enc_i(12'd4,   X0, 3'b000, T6, 7'b0010011); idx=idx+1; // 0x30: const 4
        // outer_loop @ 0x34 (idx=13):
        u_cpu.u_imem.mem[idx] = enc_b(13'd64,  T6, T0, 3'b101);             idx=idx+1; // 0x34: bge i, 4 -> after_sort (0x74)
        u_cpu.u_imem.mem[idx] = enc_i(12'd0,   X0, 3'b000, T1, 7'b0010011); idx=idx+1; // 0x38: j = 0
        u_cpu.u_imem.mem[idx] = enc_r(7'b0100000, T0, T6, 3'b000, T5);      idx=idx+1; // 0x3C: limit = 4 - i
        // inner_loop @ 0x40 (idx=16):
        u_cpu.u_imem.mem[idx] = enc_b(13'd44,  T5, T1, 3'b101);             idx=idx+1; // 0x40: bge j, limit -> outer_next (0x6C)
        u_cpu.u_imem.mem[idx] = enc_i(12'd2,   T1, 3'b001, T2, 7'b0010011); idx=idx+1; // 0x44: slli t2, j, 2 (字节偏移)
        u_cpu.u_imem.mem[idx] = enc_i(12'd0,   T2, 3'b010, T3, 7'b0000011); idx=idx+1; // 0x48: lw t3, 0(t2)  = arr[j]
        u_cpu.u_imem.mem[idx] = enc_i(12'd4,   T2, 3'b010, T4, 7'b0000011); idx=idx+1; // 0x4C: lw t4, 4(t2)  = arr[j+1]
        u_cpu.u_imem.mem[idx] = enc_b(13'd12,  T3, T4, 3'b101);             idx=idx+1; // 0x50: bge t4, t3 -> no_swap (0x5C)
        u_cpu.u_imem.mem[idx] = enc_s(12'd0,   T4, T2, 3'b010);             idx=idx+1; // 0x54: sw t4, 0(t2)
        u_cpu.u_imem.mem[idx] = enc_s(12'd4,   T3, T2, 3'b010);             idx=idx+1; // 0x58: sw t3, 4(t2)
        // no_swap @ 0x5C:
        u_cpu.u_imem.mem[idx] = enc_i(12'd1,   T1, 3'b000, T1, 7'b0010011); idx=idx+1; // 0x5C: j++
        u_cpu.u_imem.mem[idx] = enc_j(-21'd32, X0);                         idx=idx+1; // 0x60: jal x0, inner_loop (0x40)
        // (pad to keep offsets simple)
        u_cpu.u_imem.mem[idx] = 32'h0000_0013;                              idx=idx+1; // 0x64: nop
        u_cpu.u_imem.mem[idx] = 32'h0000_0013;                              idx=idx+1; // 0x68: nop
        // outer_next @ 0x6C:
        u_cpu.u_imem.mem[idx] = enc_i(12'd1,   T0, 3'b000, T0, 7'b0010011); idx=idx+1; // 0x6C: i++
        u_cpu.u_imem.mem[idx] = enc_j(-21'd60, X0);                         idx=idx+1; // 0x70: jal x0, outer_loop (0x34)

        // ===== after_sort @ 0x74: 调用函数 poly(arr[4], arr[3]) =====
        u_cpu.u_imem.mem[idx] = enc_i(12'd16,  X0, 3'b010, A0, 7'b0000011); idx=idx+1; // 0x74: a0 = arr[4] = 9
        u_cpu.u_imem.mem[idx] = enc_i(12'd12,  X0, 3'b010, A1, 7'b0000011); idx=idx+1; // 0x78: a1 = arr[3] = 7
        u_cpu.u_imem.mem[idx] = enc_j(21'd12,  RA);                         idx=idx+1; // 0x7C: jal ra, poly (0x88)
        u_cpu.u_imem.mem[idx] = enc_s(12'd20,  A0, X0, 3'b010);             idx=idx+1; // 0x80: sw a0, 20(x0) (返回值落盘)
        u_cpu.u_imem.mem[idx] = 32'h0010_0073;                              idx=idx+1; // 0x84: ebreak (停机)

        // ===== poly(a0, a1) @ 0x88: return a0 * a1 + a0 / 3 =====
        u_cpu.u_imem.mem[idx] = enc_i(-12'd4,  SP, 3'b000, SP, 7'b0010011); idx=idx+1; // 0x88: addi sp, sp, -4 (压栈)
        u_cpu.u_imem.mem[idx] = enc_s(12'd0,   RA, SP, 3'b010);             idx=idx+1; // 0x8C: sw ra, 0(sp)
        u_cpu.u_imem.mem[idx] = enc_r(7'b0000001, A1, A0, 3'b000, T0);      idx=idx+1; // 0x90: mul t0, a0, a1 (63)
        u_cpu.u_imem.mem[idx] = enc_i(12'd3,   X0, 3'b000, T1, 7'b0010011); idx=idx+1; // 0x94: addi t1, x0, 3
        u_cpu.u_imem.mem[idx] = enc_r(7'b0000001, T1, A0, 3'b100, T2);      idx=idx+1; // 0x98: div t2, a0, t1 (3)
        u_cpu.u_imem.mem[idx] = enc_r(7'b0000000, T2, T0, 3'b000, A0);      idx=idx+1; // 0x9C: add a0, t0, t2 (66)
        u_cpu.u_imem.mem[idx] = enc_i(12'd0,   SP, 3'b010, RA, 7'b0000011); idx=idx+1; // 0xA0: lw ra, 0(sp) (出栈)
        u_cpu.u_imem.mem[idx] = enc_i(12'd4,   SP, 3'b000, SP, 7'b0010011); idx=idx+1; // 0xA4: addi sp, sp, 4
        u_cpu.u_imem.mem[idx] = enc_i(12'd0,   RA, 3'b000, X0, 7'b1100111); idx=idx+1; // 0xA8: jalr x0, 0(ra)

        rst_n = 1'b0;
        #22;
        rst_n = 1'b1;

        // 最多跑 200 拍，遇到 ebreak (0x00100073) 自动停
        cycles = 0;
        while (cycles < 200 && instr !== 32'h0010_0073) begin
            @(posedge clk); #1;
            cycles = cycles + 1;
        end

        $display("Executed %0d clock cycles, halted at PC = 0x%08h", cycles, pc);
        chk(u_cpu.u_dmem.mem[0], -32'd3, "arr[0]_sorted");
        chk(u_cpu.u_dmem.mem[1],  32'd1, "arr[1]_sorted");
        chk(u_cpu.u_dmem.mem[2],  32'd5, "arr[2]_sorted");
        chk(u_cpu.u_dmem.mem[3],  32'd7, "arr[3]_sorted");
        chk(u_cpu.u_dmem.mem[4],  32'd9, "arr[4]_sorted");
        chk(u_cpu.u_dmem.mem[5],  32'd66, "poly(9,7)_return_val");
        chk(u_cpu.u_regfile.regs[A0], 32'd66, "a0_return_reg");
        chk(u_cpu.u_regfile.regs[SP], 32'h3FC, "sp_balanced");
        chk(pc, 32'h0000_0084, "halted_at_ebreak");

        if (errors == 0)
            $display("=== tb_cpu_rv32im_c_demo PASS: 0 error ===");
        else
            $display("=== tb_cpu_rv32im_c_demo FAIL: %0d error ===", errors);
        $finish;
    end
endmodule
