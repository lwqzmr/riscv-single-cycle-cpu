`timescale 1ns / 1ps

module tb_r2_08_byte_mem;

    reg         clk;
    reg         rst_n;

    wire [31:0] pc;
    wire [31:0] instr;
    wire [31:0] alu_y;
    wire        mem_we;
    wire [31:0] mem_addr;
    wire [31:0] mem_wdata;
    wire [31:0] mem_rdata;

    integer error_cnt;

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

    initial begin
        clk = 0;
        forever #5 clk = ~clk;
    end

    task check_word;
        input [31:0] byte_addr;
        input [31:0] expected;
        input [255:0] name;
        begin
            if (u_cpu.u_dmem.mem[byte_addr[9:2]] !== expected) begin
                $display("ERROR: %0s addr=%h expected=%h got=%h",
                         name, byte_addr, expected, u_cpu.u_dmem.mem[byte_addr[9:2]]);
                error_cnt = error_cnt + 1;
            end else begin
                $display("PASS: %0s addr=%h = %h", name, byte_addr, expected);
            end
        end
    endtask

    initial begin
        $dumpfile("wave_r2.vcd");
        $dumpvars(0, tb_r2_08_byte_mem);

        error_cnt = 0;
        rst_n = 0;
        #20;
        $readmemh("r2_08_byte_mem.hex", u_cpu.u_imem.mem);
        rst_n = 1;

        #300;

        check_word(32'h0000_0000, 32'h1122_AA44, "sb byte1 / sw 0x1122AA44");
        check_word(32'h0000_0004, 32'hFFFF_FFAA, "lb sign extend 0xAA");
        check_word(32'h0000_0008, 32'h0000_00AA, "lbu zero extend 0xAA");

        if (error_cnt == 0)
            $display("=== tb_r2_08_byte_mem PASS: 0 error ===");
        else
            $display("=== tb_r2_08_byte_mem FAIL: %0d error ===", error_cnt);

        $finish;
    end

endmodule