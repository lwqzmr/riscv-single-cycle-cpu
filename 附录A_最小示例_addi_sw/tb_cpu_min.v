`timescale 1ns / 1ps

module tb_cpu_min;

    reg clk;
    reg rst_n;

    wire [31:0] pc, instr, alu_y, mem_addr, mem_wdata, mem_rdata;
    wire        mem_we;

    cpu_min u_cpu (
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

    // 时钟：周期 10ns
    initial clk = 1'b0;
    always #5 clk = ~clk;

    // 复位，然后跑 6 个周期
    initial begin
        rst_n = 1'b0;
        #12 rst_n = 1'b1;
        #60;
        $display("================================");
        $display("x1      = %0d", u_cpu.regs[1]);
        $display("dmem[0] = %0d", u_cpu.dmem[0]);
        $display("================================");
        $finish;
    end

    // 每个周期打印一行，方便和波形对照
    always @(negedge clk) begin
        if (rst_n)
            $display("PC=%h instr=%h alu_y=%h mem_we=%b addr=%h wdata=%h dmem0=%0d",
                     pc, instr, alu_y, mem_we, mem_addr, mem_wdata, u_cpu.dmem[0]);
    end

endmodule
