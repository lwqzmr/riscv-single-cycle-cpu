`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer:changbohan 
// 
// Create Date: 2026/12/08 14:35:18
// Design Name: tb_dmem.v
// Module Name: tb_dmem
// Project Name: 
// Target Devices: 
// Tool Versions: 
// Description: dmem 单元测试：组合读、上升沿写、mem_we 判据、addr[7:2]
// 
// Dependencies: 
// 
// Prevision:
// Revision 0.01 - File Created
// Additional Comments:
// 
//////////////////////////////////////////////////////////////////////////////////

module tb_dmem;
    reg         clk;
    reg         mem_we;
    reg  [2:0]  mem_op;
    reg  [31:0] addr;
    reg  [31:0] wdata;
    wire [31:0] rdata;
    integer     errors;

    dmem u_dut (
        .clk    (clk),
        .mem_we (mem_we),
        .mem_op (mem_op),
        .addr   (addr),
        .wdata  (wdata),
        .rdata  (rdata)
    );

    initial clk = 1'b0;
    always #5 clk = ~clk;

    task check_rd;
        input [2:0]   op;
        input [31:0]  a;
        input [31:0]  exp;
        input [127:0] tag;
        begin
            mem_we = 1'b0; mem_op = op; addr = a; #1;
            if (rdata !== exp) begin
                $display("FAIL [%0s]: rdata=0x%08h exp=0x%08h", tag, rdata, exp);
                errors = errors + 1;
            end
        end
    endtask

    initial begin
        errors = 0;
        mem_we = 1'b0; mem_op = 3'b010; addr = 32'd0; wdata = 32'd0;
        #2;
        check_rd(3'b010, 32'h0000_0000, 32'h0000_0000, "init_zero");

        // sw 0x11223344 -> addr 0
        mem_we = 1'b1; mem_op = 3'b010; addr = 32'h0000_0000; wdata = 32'h1122_3344;
        @(posedge clk); #1;
        check_rd(3'b010, 32'h0000_0000, 32'h1122_3344, "lw_word");

        // sb 0xAA -> byte 1 (addr 1), 其余字节不动 -> 0x1122AA44
        mem_we = 1'b1; mem_op = 3'b000; addr = 32'h0000_0001; wdata = 32'h0000_00AA;
        @(posedge clk); #1;
        check_rd(3'b010, 32'h0000_0000, 32'h1122_AA44, "sb_byte1_word");
        check_rd(3'b000, 32'h0000_0001, 32'hFFFF_FFAA, "lb_sign_ext");
        check_rd(3'b100, 32'h0000_0001, 32'h0000_00AA, "lbu_zero_ext");

        // sh 0x8001 -> upper halfword (addr 2) -> 0x8001AA44
        mem_we = 1'b1; mem_op = 3'b001; addr = 32'h0000_0002; wdata = 32'h0000_8001;
        @(posedge clk); #1;
        check_rd(3'b010, 32'h0000_0000, 32'h8001_AA44, "sh_hi_word");
        check_rd(3'b001, 32'h0000_0002, 32'hFFFF_8001, "lh_sign_ext");
        check_rd(3'b101, 32'h0000_0002, 32'h0000_8001, "lhu_zero_ext");
        check_rd(3'b001, 32'h0000_0000, 32'hFFFF_AA44, "lh_lo_neg");
        check_rd(3'b101, 32'h0000_0000, 32'h0000_AA44, "lhu_lo_pos");

        // mem_we=0 不应写入
        mem_we = 1'b0; mem_op = 3'b010; addr = 32'h0000_0000; wdata = 32'hDEAD_BEEF;
        @(posedge clk); #1;
        check_rd(3'b010, 32'h0000_0000, 32'h8001_AA44, "we0_protect");

        if (errors == 0)
            $display("=== tb_dmem PASS: 0 error ===");
        else
            $display("=== tb_dmem FAIL: %0d error ===", errors);
        $finish;
    end
endmodule

