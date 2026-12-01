//==========================================================
// cpu_min.v   教学用最小单周期 CPU（只支持 addi 和 sw）
// 程序：
//   0x00  addi x1, x0, 8      x1 = 8
//   0x04  sw   x1, 0(x0)      mem[0] = 8
// 说明：这是讲义附录 A 的示例，不是期末作业答案。
//==========================================================
module cpu_min (
    input  wire        clk,
    input  wire        rst_n,
    output wire [31:0] pc,
    output wire [31:0] instr,
    output wire [31:0] alu_y,
    output wire        mem_we,
    output wire [31:0] mem_addr,
    output wire [31:0] mem_wdata,
    output wire [31:0] mem_rdata
);

    integer i;

    // ---------- 1. 取指：PC 寄存器 ----------
    reg [31:0] pc_reg;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) pc_reg <= 32'd0;
        else        pc_reg <= pc_reg + 32'd4;   // 本例只做顺序执行
    end
    assign pc = pc_reg;

    // ---------- 2. 指令存储器（组合读） ----------
    reg [31:0] imem [0:63];
    initial begin
        for (i = 0; i < 64; i = i + 1)
            imem[i] = 32'h00000013;             // 先全填 nop
        imem[0] = 32'h00800093;                 // addi x1, x0, 8
        imem[1] = 32'h00102023;                 // sw   x1, 0(x0)
    end
    assign instr = imem[pc_reg[7:2]];           // 注意取 [7:2]

    // ---------- 3. 译码（只认两条指令） ----------
    wire [6:0] opcode = instr[6:0];
    wire [4:0] rd     = instr[11:7];
    wire [4:0] rs1    = instr[19:15];
    wire [4:0] rs2    = instr[24:20];

    wire is_addi = (opcode == 7'b0010011);
    wire is_sw   = (opcode == 7'b0100011);

    // ---------- 4. 立即数 ----------
    wire [31:0] imm_i = {{20{instr[31]}}, instr[31:20]};
    wire [31:0] imm_s = {{20{instr[31]}}, instr[31:25], instr[11:7]};

    // ---------- 5. 寄存器堆 ----------
    reg [31:0] regs [0:31];
    initial begin
        for (i = 0; i < 32; i = i + 1) regs[i] = 32'd0;
    end

    wire [31:0] rs1_data = (rs1 == 5'd0) ? 32'd0 : regs[rs1];
    wire [31:0] rs2_data = (rs2 == 5'd0) ? 32'd0 : regs[rs2];

    always @(posedge clk) begin
        if (is_addi && rd != 5'd0)
            regs[rd] <= alu_y;
    end

    // ---------- 6. 执行：本例只有一个加法器 ----------
    wire [31:0] alu_b = is_addi ? imm_i : imm_s;
    assign alu_y = rs1_data + alu_b;

    // ---------- 7. 数据存储器 ----------
    reg [31:0] dmem [0:63];
    initial begin
        for (i = 0; i < 64; i = i + 1) dmem[i] = 32'd0;
    end

    assign mem_we    = is_sw;
    assign mem_addr  = alu_y;
    assign mem_wdata = rs2_data;
    assign mem_rdata = dmem[mem_addr[7:2]];

    always @(posedge clk) begin
        if (mem_we)
            dmem[mem_addr[7:2]] <= mem_wdata;
    end

endmodule
