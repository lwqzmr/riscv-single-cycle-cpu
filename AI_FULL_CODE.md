# 全仓库代码（供 AI 阅读）
> 本文件由 `tools/bundle_for_ai.py` 自动生成，**不要手改**。
> 代码更新后重跑脚本即可。项目说明见仓库根目录的 `for-ai.md`。

## 文件清单
- `rtl/alu.v`
- `rtl/branch_unit.v`
- `rtl/cpu_top.v`
- `rtl/decoder.v`
- `rtl/dmem.v`
- `rtl/imem.v`
- `rtl/imm_gen.v`
- `rtl/mul_unit.v`
- `rtl/pc.v`
- `rtl/regfile.v`
- `tb/tb_alu.v`
- `tb/tb_branch_unit.v`
- `tb/tb_cpu_rv32i_alu_u.v`
- `tb/tb_cpu_rv32i_ctrl.v`
- `tb/tb_cpu_rv32i_mem.v`
- `tb/tb_cpu_rv32im_c_demo.v`
- `tb/tb_cpu_rv32m.v`
- `tb/tb_cpu_top.v`
- `tb/tb_cpu_w3_sum.v`
- `tb/tb_cpu_w4_all.v`
- `tb/tb_cpu_w4_full.v`
- `tb/tb_cpu_w4_jal.v`
- `tb/tb_decoder.v`
- `tb/tb_dmem.v`
- `tb/tb_imem.v`
- `tb/tb_imm_gen.v`
- `tb/tb_mul_unit.v`
- `tb/tb_pc.v`
- `tb/tb_regfile.v`
- `prog/12_ctrl_flow.hex`
- `prog/r2_12_bltu_bgeu.hex`
- `prog/w2_add_sw.hex`
- `prog/w2_add_sw.s`
- `prog/w3_sum.hex`
- `prog/w3_sum.s`
- `prog/w4_all.hex`
- `prog/w4_all.s`
- `prog/w4_full.hex`
- `prog/w4_full.s`
- `prog/w4_jal.hex`
- `prog/w4_jal.s`
- `docs/interface.md`
- `for-ai.md`

---

## `rtl/alu.v`

````verilog
//==========================================================
// 文件名  : alu.v
// 模块名  : alu
// 功能    : 32 位算术逻辑单元，完整覆盖 RV32I 10 种运算
// 日期    : 2026-12-15
// 接口版本: v2.0（docs/interface.md §2.6）
//==========================================================
`timescale 1ns / 1ps

module alu (
    input  wire [31:0] a,
    input  wire [31:0] b,
    input  wire [3:0]  alu_op,
    output reg  [31:0] y
);

    localparam [3:0] ALU_ADD  = 4'b0000;
    localparam [3:0] ALU_SUB  = 4'b0001;
    localparam [3:0] ALU_AND  = 4'b0010;
    localparam [3:0] ALU_OR   = 4'b0011;
    localparam [3:0] ALU_XOR  = 4'b0100;
    localparam [3:0] ALU_SLL  = 4'b0101;
    localparam [3:0] ALU_SRL  = 4'b0110;
    localparam [3:0] ALU_SRA  = 4'b0111;
    localparam [3:0] ALU_SLT  = 4'b1000;
    localparam [3:0] ALU_SLTU = 4'b1001;

    wire [4:0] shamt = b[4:0];

    always @(*) begin
        case (alu_op)
            ALU_ADD : y = a + b;
            ALU_SUB : y = a - b;
            ALU_AND : y = a & b;
            ALU_OR  : y = a | b;
            ALU_XOR : y = a ^ b;
            ALU_SLL : y = a << shamt;
            ALU_SRL : y = a >> shamt;
            ALU_SRA : y = $signed(a) >>> shamt;
            ALU_SLT : y = ($signed(a) < $signed(b)) ? 32'd1 : 32'd0;
            ALU_SLTU: y = (a < b) ? 32'd1 : 32'd0;
            default : y = 32'd0;
        endcase
    end

endmodule
````

## `rtl/branch_unit.v`

````verilog
//==========================================================
// 文件名  : branch_unit.v
// 模块名  : branch_unit
// 功能    : 分支条件比较，支持 RV32I 全部 6 种分支（beq/bne/blt/bge/bltu/bgeu）
// 日期    : 2026-12-15
// 接口版本: v2.0（docs/interface.md §2.7）
//==========================================================
`timescale 1ns / 1ps

module branch_unit (
    input  wire [31:0] a,
    input  wire [31:0] b,
    input  wire [2:0]  branch_op,
    output reg         taken
);

    localparam [2:0] BR_NONE = 3'b000;
    localparam [2:0] BR_BEQ  = 3'b001;
    localparam [2:0] BR_BNE  = 3'b010;
    localparam [2:0] BR_BLT  = 3'b011;
    localparam [2:0] BR_BGE  = 3'b100;
    localparam [2:0] BR_BLTU = 3'b101;
    localparam [2:0] BR_BGEU = 3'b110;

    wire eq  = (a == b);
    wire slt = ($signed(a) < $signed(b));
    wire ult = (a < b);

    always @(*) begin
        case (branch_op)
            BR_NONE: taken = 1'b0;
            BR_BEQ : taken = eq;
            BR_BNE : taken = ~eq;
            BR_BLT : taken = slt;
            BR_BGE : taken = ~slt;
            BR_BLTU: taken = ult;
            BR_BGEU: taken = ~ult;
            default: taken = 1'b0;
        endcase
    end

endmodule
````

## `rtl/cpu_top.v`

````verilog
//==========================================================
// 文件名  : cpu_top.v
// 模块名  : cpu_top
// 功能    : 完整 RV32IM（48 条指令）单周期 CPU 顶层集成（10 模块）
// 日期    : 2026-12-16
// 接口版本: v2.1（docs/interface.md §2.9，对外观测端口与 v1.0/v2.0 完全兼容）
//==========================================================
`timescale 1ns / 1ps

module cpu_top (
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

    wire [31:0] pc_i;
    wire [31:0] instr_i;
    wire [31:0] alu_y_i;
    wire        mem_we_i;
    wire [31:0] mem_rdata_i;

    wire [31:0] pc_next;
    wire [31:0] pc_plus4;
    wire [31:0] jump_target;
    wire [31:0] rs1_data;
    wire [31:0] rs2_data;
    wire [31:0] imm;
    wire [31:0] alu_a;
    wire [31:0] alu_b;
    wire [31:0] mul_y;
    wire [31:0] wdata;

    wire        reg_we;
    wire [1:0]  wb_sel;
    wire [2:0]  imm_sel;
    wire [3:0]  alu_op;
    wire [1:0]  alu_a_sel;
    wire        alu_b_sel;
    wire [2:0]  branch_op;
    wire [1:0]  jump;
    wire [2:0]  mem_op;
    wire [2:0]  mul_op;
    wire        halt;
    wire        branch_taken;
    wire        pc_sel;

    // ---------------- 1. 取指 ----------------
    pc u_pc (
        .clk     (clk),
        .rst_n   (rst_n),
        .halt    (halt),
        .pc_next (pc_next),
        .pc      (pc_i)
    );

    imem u_imem (
        .addr  (pc_i),
        .instr (instr_i)
    );

    // ---------------- 2. 译码 ----------------
    decoder u_decoder (
        .instr     (instr_i),
        .reg_we    (reg_we),
        .mem_we    (mem_we_i),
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

    imm_gen u_imm_gen (
        .instr   (instr_i),
        .imm_sel (imm_sel),
        .imm     (imm)
    );

    // ---------------- 3. 读寄存器 ----------------
    regfile u_regfile (
        .clk      (clk),
        .reg_we   (reg_we),
        .rs1      (instr_i[19:15]),
        .rs2      (instr_i[24:20]),
        .rd       (instr_i[11:7]),
        .wdata    (wdata),
        .rs1_data (rs1_data),
        .rs2_data (rs2_data)
    );

    // ---------------- 4. 执行 ----------------
    // ALU A 口三选一：00=rs1_data / 01=pc / 10=0（lui 专用）
    assign alu_a = (alu_a_sel == 2'b01) ? pc_i   :
                   (alu_a_sel == 2'b10) ? 32'd0  : rs1_data;
    assign alu_b = alu_b_sel ? imm : rs2_data;

    alu u_alu (
        .a      (alu_a),
        .b      (alu_b),
        .alu_op (alu_op),
        .y      (alu_y_i)
    );

    mul_unit u_mul_unit (
        .a      (rs1_data),
        .b      (rs2_data),
        .mul_op (mul_op),
        .y      (mul_y)
    );

    branch_unit u_branch_unit (
        .a         (rs1_data),
        .b         (rs2_data),
        .branch_op (branch_op),
        .taken     (branch_taken)
    );

    // ---------------- 5. 访存 ----------------
    assign mem_addr  = alu_y_i;
    assign mem_wdata = rs2_data;

    dmem u_dmem (
        .clk    (clk),
        .mem_we (mem_we_i),
        .mem_op (mem_op),
        .addr   (mem_addr),
        .wdata  (mem_wdata),
        .rdata  (mem_rdata_i)
    );

    // ---------------- 6. 写回（四选一：00 ALU / 01 MEM / 10 PC+4 / 11 MUL） ----------------
    assign wdata = (wb_sel == 2'b01) ? mem_rdata_i :
                   (wb_sel == 2'b10) ? pc_plus4    :
                   (wb_sel == 2'b11) ? mul_y       : alu_y_i;

    // ---------------- 7. 下一条 PC ----------------
    assign pc_plus4    = pc_i + 32'd4;
    // jalr（jump==2'b10）按 RISC-V 规范必须清除目标地址最低位
    assign jump_target = (jump == 2'b10) ? {alu_y_i[31:1], 1'b0} : alu_y_i;
    assign pc_sel      = (jump != 2'b00) | branch_taken;
    assign pc_next     = pc_sel ? jump_target : pc_plus4;

    // ---------------- 8. 观测端口 ----------------
    assign pc        = pc_i;
    assign instr     = instr_i;
    assign alu_y     = alu_y_i;
    assign mem_we    = mem_we_i;
    assign mem_rdata = mem_rdata_i;

endmodule
````

## `rtl/decoder.v`

````verilog
//==========================================================
// 文件名  : decoder.v
// 模块名  : decoder
// 功能    : 完整 RV32IM（40 条 RV32I + 8 条 RV32M = 48 条指令）主译码器
// 日期    : 2026-12-16
// 接口版本: v2.1（docs/interface.md §2.3）
//==========================================================
`timescale 1ns / 1ps

module decoder (
    input  wire [31:0] instr,
    output reg         reg_we,
    output reg         mem_we,
    output reg  [1:0]  wb_sel,
    output reg  [2:0]  imm_sel,
    output reg  [3:0]  alu_op,
    output reg  [1:0]  alu_a_sel,
    output reg         alu_b_sel,
    output reg  [2:0]  branch_op,
    output reg  [1:0]  jump,
    output reg  [2:0]  mem_op,
    output reg  [2:0]  mul_op,
    output reg         halt
);

    localparam [1:0] WB_ALU   = 2'b00;
    localparam [1:0] WB_MEM   = 2'b01;
    localparam [1:0] WB_PC4   = 2'b10;
    localparam [1:0] WB_MUL   = 2'b11;

    localparam [2:0] IMM_I    = 3'b000;
    localparam [2:0] IMM_S    = 3'b001;
    localparam [2:0] IMM_B    = 3'b010;
    localparam [2:0] IMM_J    = 3'b011;
    localparam [2:0] IMM_U    = 3'b100;

    localparam [3:0] ALU_ADD  = 4'b0000;
    localparam [3:0] ALU_SUB  = 4'b0001;
    localparam [3:0] ALU_AND  = 4'b0010;
    localparam [3:0] ALU_OR   = 4'b0011;
    localparam [3:0] ALU_XOR  = 4'b0100;
    localparam [3:0] ALU_SLL  = 4'b0101;
    localparam [3:0] ALU_SRL  = 4'b0110;
    localparam [3:0] ALU_SRA  = 4'b0111;
    localparam [3:0] ALU_SLT  = 4'b1000;
    localparam [3:0] ALU_SLTU = 4'b1001;

    localparam [1:0] A_RS1    = 2'b00;
    localparam [1:0] A_PC     = 2'b01;
    localparam [1:0] A_ZERO   = 2'b10;

    localparam [2:0] BR_NONE  = 3'b000;
    localparam [2:0] BR_BEQ   = 3'b001;
    localparam [2:0] BR_BNE   = 3'b010;
    localparam [2:0] BR_BLT   = 3'b011;
    localparam [2:0] BR_BGE   = 3'b100;
    localparam [2:0] BR_BLTU  = 3'b101;
    localparam [2:0] BR_BGEU  = 3'b110;

    localparam [1:0] JMP_NONE = 2'b00;
    localparam [1:0] JMP_JAL  = 2'b01;
    localparam [1:0] JMP_JALR = 2'b10;

    wire [6:0] opcode = instr[6:0];
    wire [2:0] funct3 = instr[14:12];
    wire [6:0] funct7 = instr[31:25];

    always @(*) begin
        // 默认安全值
        reg_we    = 1'b0;
        mem_we    = 1'b0;
        wb_sel    = WB_ALU;
        imm_sel   = IMM_I;
        alu_op    = ALU_ADD;
        alu_a_sel = A_RS1;
        alu_b_sel = 1'b0;
        branch_op = BR_NONE;
        jump      = JMP_NONE;
        mem_op    = 3'b010;   // 默认整字，方便波形观测
        mul_op    = 3'b000;
        halt      = 1'b0;

        case (opcode)
            // ---------------- I 型运算（9 条） ----------------
            7'b0010011: begin
                imm_sel   = IMM_I;
                alu_a_sel = A_RS1;
                alu_b_sel = 1'b1;
                wb_sel    = WB_ALU;
                case (funct3)
                    3'b000: begin reg_we = 1'b1; alu_op = ALU_ADD;  end // addi
                    3'b010: begin reg_we = 1'b1; alu_op = ALU_SLT;  end // slti
                    3'b011: begin reg_we = 1'b1; alu_op = ALU_SLTU; end // sltiu
                    3'b100: begin reg_we = 1'b1; alu_op = ALU_XOR;  end // xori
                    3'b110: begin reg_we = 1'b1; alu_op = ALU_OR;   end // ori
                    3'b111: begin reg_we = 1'b1; alu_op = ALU_AND;  end // andi
                    3'b001: begin
                        if (funct7 == 7'b0000000) begin
                            reg_we = 1'b1; alu_op = ALU_SLL;            // slli
                        end
                    end
                    3'b101: begin
                        if (funct7 == 7'b0000000) begin
                            reg_we = 1'b1; alu_op = ALU_SRL;            // srli
                        end else if (funct7 == 7'b0100000) begin
                            reg_we = 1'b1; alu_op = ALU_SRA;            // srai
                        end
                    end
                    default: reg_we = 1'b0;
                endcase
            end

            // ---------------- R 型运算（RV32I 10 条 + RV32M 8 条） ----------------
            7'b0110011: begin
                imm_sel   = IMM_I;
                alu_a_sel = A_RS1;
                alu_b_sel = 1'b0;
                if (funct7 == 7'b0000001) begin
                    // RV32M：mul/mulh/mulhsu/mulhu/div/divu/rem/remu
                    reg_we = 1'b1;
                    wb_sel = WB_MUL;
                    mul_op = funct3;
                end else begin
                    wb_sel = WB_ALU;
                    case (funct3)
                        3'b000: begin
                            if (funct7 == 7'b0000000) begin
                                reg_we = 1'b1; alu_op = ALU_ADD;            // add
                            end else if (funct7 == 7'b0100000) begin
                                reg_we = 1'b1; alu_op = ALU_SUB;            // sub
                            end
                        end
                        3'b001: if (funct7 == 7'b0000000) begin reg_we = 1'b1; alu_op = ALU_SLL;  end // sll
                        3'b010: if (funct7 == 7'b0000000) begin reg_we = 1'b1; alu_op = ALU_SLT;  end // slt
                        3'b011: if (funct7 == 7'b0000000) begin reg_we = 1'b1; alu_op = ALU_SLTU; end // sltu
                        3'b100: if (funct7 == 7'b0000000) begin reg_we = 1'b1; alu_op = ALU_XOR;  end // xor
                        3'b101: begin
                            if (funct7 == 7'b0000000) begin
                                reg_we = 1'b1; alu_op = ALU_SRL;            // srl
                            end else if (funct7 == 7'b0100000) begin
                                reg_we = 1'b1; alu_op = ALU_SRA;            // sra
                            end
                        end
                        3'b110: if (funct7 == 7'b0000000) begin reg_we = 1'b1; alu_op = ALU_OR;   end // or
                        3'b111: if (funct7 == 7'b0000000) begin reg_we = 1'b1; alu_op = ALU_AND;  end // and
                        default: reg_we = 1'b0;
                    endcase
                end
            end

            // ---------------- U 型：lui / auipc（2 条） ----------------
            7'b0110111: begin                                           // lui
                reg_we    = 1'b1;
                wb_sel    = WB_ALU;
                imm_sel   = IMM_U;
                alu_op    = ALU_ADD;
                alu_a_sel = A_ZERO;
                alu_b_sel = 1'b1;
            end
            7'b0010111: begin                                           // auipc
                reg_we    = 1'b1;
                wb_sel    = WB_ALU;
                imm_sel   = IMM_U;
                alu_op    = ALU_ADD;
                alu_a_sel = A_PC;
                alu_b_sel = 1'b1;
            end

            // ---------------- Load（5 条：lb/lh/lw/lbu/lhu） ----------------
            7'b0000011: begin
                if (funct3 == 3'b000 || funct3 == 3'b001 || funct3 == 3'b010 ||
                    funct3 == 3'b100 || funct3 == 3'b101) begin
                    reg_we    = 1'b1;
                    wb_sel    = WB_MEM;
                    imm_sel   = IMM_I;
                    alu_op    = ALU_ADD;
                    alu_a_sel = A_RS1;
                    alu_b_sel = 1'b1;
                    mem_op    = funct3;
                end
            end

            // ---------------- Store（3 条：sb/sh/sw） ----------------
            7'b0100011: begin
                if (funct3 == 3'b000 || funct3 == 3'b001 || funct3 == 3'b010) begin
                    mem_we    = 1'b1;
                    imm_sel   = IMM_S;
                    alu_op    = ALU_ADD;
                    alu_a_sel = A_RS1;
                    alu_b_sel = 1'b1;
                    mem_op    = funct3;
                end
            end

            // ---------------- Branch（6 条） ----------------
            7'b1100011: begin
                imm_sel   = IMM_B;
                alu_op    = ALU_ADD;
                alu_a_sel = A_PC;
                alu_b_sel = 1'b1;
                case (funct3)
                    3'b000: branch_op = BR_BEQ;
                    3'b001: branch_op = BR_BNE;
                    3'b100: branch_op = BR_BLT;
                    3'b101: branch_op = BR_BGE;
                    3'b110: branch_op = BR_BLTU;
                    3'b111: branch_op = BR_BGEU;
                    default: branch_op = BR_NONE;
                endcase
            end

            // ---------------- Jump（2 条：jal / jalr） ----------------
            7'b1101111: begin                                           // jal
                reg_we    = 1'b1;
                wb_sel    = WB_PC4;
                imm_sel   = IMM_J;
                alu_op    = ALU_ADD;
                alu_a_sel = A_PC;
                alu_b_sel = 1'b1;
                jump      = JMP_JAL;
            end
            7'b1100111: begin                                           // jalr
                if (funct3 == 3'b000) begin
                    reg_we    = 1'b1;
                    wb_sel    = WB_PC4;
                    imm_sel   = IMM_I;
                    alu_op    = ALU_ADD;
                    alu_a_sel = A_RS1;
                    alu_b_sel = 1'b1;
                    jump      = JMP_JALR;
                end
            end

            // ---------------- Fence（1 条，单周期作 nop） ----------------
            7'b0001111: begin
                // 安全默认即 nop
            end

            // ---------------- System（2 条：ecall / ebreak 停机） ----------------
            7'b1110011: begin
                if (funct3 == 3'b000 && instr[19:15] == 5'd0 && instr[11:7] == 5'd0 &&
                    (instr[31:20] == 12'h000 || instr[31:20] == 12'h001)) begin
                    halt = 1'b1;
                end
            end

            default: ;
        endcase
    end

endmodule
````

## `rtl/dmem.v`

````verilog
//==========================================================
// 文件名  : dmem.v
// 模块名  : dmem
// 功能    : 256 字 x 32 位数据存储器（RAM），支持小端序字节/半字/整字读写
// 日期    : 2026-12-15
// 接口版本: v2.0（docs/interface.md §2.8）
//==========================================================
`timescale 1ns / 1ps

module dmem (
    input  wire        clk,
    input  wire        mem_we,
    input  wire [2:0]  mem_op,
    input  wire [31:0] addr,
    input  wire [31:0] wdata,
    output reg  [31:0] rdata
);

    localparam [2:0] MEM_B  = 3'b000;  // lb / sb
    localparam [2:0] MEM_H  = 3'b001;  // lh / sh
    localparam [2:0] MEM_W  = 3'b010;  // lw / sw
    localparam [2:0] MEM_BU = 3'b100;  // lbu
    localparam [2:0] MEM_HU = 3'b101;  // lhu

    reg [31:0] mem [0:255];

    integer i;

    initial begin
        for (i = 0; i < 256; i = i + 1) begin
            mem[i] = 32'd0;
        end
    end

    wire [7:0]  widx      = addr[9:2];
    wire [1:0]  boff      = addr[1:0];
    wire [31:0] word_data = mem[widx];

    reg  [7:0]  byte_val;
    reg  [15:0] half_val;

    // 组合读：小端序截取字节/半字并做符号或零扩展
    always @(*) begin
        case (boff)
            2'b00: byte_val = word_data[7:0];
            2'b01: byte_val = word_data[15:8];
            2'b10: byte_val = word_data[23:16];
            2'b11: byte_val = word_data[31:24];
        endcase

        half_val = boff[1] ? word_data[31:16] : word_data[15:0];

        case (mem_op)
            MEM_B  : rdata = {{24{byte_val[7]}},  byte_val};
            MEM_H  : rdata = {{16{half_val[15]}}, half_val};
            MEM_W  : rdata = word_data;
            MEM_BU : rdata = {24'd0, byte_val};
            MEM_HU : rdata = {16'd0, half_val};
            default: rdata = word_data;
        endcase
    end

    // 时序写：上升沿按 mem_op 与 addr[1:0] 只写目标字节/半字/整字
    always @(posedge clk) begin
        if (mem_we) begin
            case (mem_op)
                MEM_B: begin
                    case (boff)
                        2'b00: mem[widx][7:0]   <= wdata[7:0];
                        2'b01: mem[widx][15:8]  <= wdata[7:0];
                        2'b10: mem[widx][23:16] <= wdata[7:0];
                        2'b11: mem[widx][31:24] <= wdata[7:0];
                    endcase
                end
                MEM_H: begin
                    if (boff[1]) begin
                        mem[widx][31:16] <= wdata[15:0];
                    end else begin
                        mem[widx][15:0]  <= wdata[15:0];
                    end
                end
                MEM_W: begin
                    mem[widx] <= wdata;
                end
                default: ;
            endcase
        end
    end

endmodule
````

## `rtl/imem.v`

````verilog
//==========================================================
// 文件名  : imem.v
// 模块名  : imem
// 功能    : 256 字 x 32 位指令存储器（ROM），组合读，越界返回 nop
// 日期    : 2026-12-15
// 接口版本: v2.0（docs/interface.md §2.2）
//==========================================================
`timescale 1ns / 1ps

module imem (
    input  wire [31:0] addr,
    output wire [31:0] instr
);

    localparam [31:0] NOP = 32'h0000_0013;

    reg [31:0] mem [0:255];

    integer i;

    initial begin
        for (i = 0; i < 256; i = i + 1) begin
            mem[i] = NOP;
        end
    end

    // 组合读：超出 256 字（1024 B）区间返回 nop，避免地址回卷
    assign instr = (addr[31:10] != 22'd0) ? NOP : mem[addr[9:2]];

endmodule
````

## `rtl/imm_gen.v`

````verilog
//==========================================================
// 文件名  : imm_gen.v
// 模块名  : imm_gen
// 功能    : I / S / B / J / U 五种格式的立即数生成
// 日期    : 2026-12-15
// 接口版本: v2.0（docs/interface.md §2.4）
//==========================================================
`timescale 1ns / 1ps

module imm_gen (
    input  wire [31:0] instr,
    input  wire [2:0]  imm_sel,
    output reg  [31:0] imm
);

    localparam [2:0] IMM_I = 3'b000;
    localparam [2:0] IMM_S = 3'b001;
    localparam [2:0] IMM_B = 3'b010;
    localparam [2:0] IMM_J = 3'b011;
    localparam [2:0] IMM_U = 3'b100;

    wire sign = instr[31];

    always @(*) begin
        case (imm_sel)
            IMM_I: imm = {{20{sign}}, instr[31:20]};
            IMM_S: imm = {{20{sign}}, instr[31:25], instr[11:7]};
            IMM_B: imm = {{19{sign}}, instr[31], instr[7],
                          instr[30:25], instr[11:8], 1'b0};
            IMM_J: imm = {{11{sign}}, instr[31], instr[19:12],
                          instr[20], instr[30:21], 1'b0};
            IMM_U: imm = {instr[31:12], 12'd0};
            default: imm = 32'd0;
        endcase
    end

endmodule
````

## `rtl/mul_unit.v`

````verilog
//==========================================================
// 文件名  : mul_unit.v
// 模块名  : mul_unit
// 功能    : RV32M 乘除法扩展单元（mul/mulh/mulhsu/mulhu/div/divu/rem/remu）
// 日期    : 2026-12-16
// 接口版本: v2.1（docs/interface.md §2.10）
//==========================================================
`timescale 1ns / 1ps

module mul_unit (
    input  wire [31:0] a,
    input  wire [31:0] b,
    input  wire [2:0]  mul_op,
    output reg  [31:0] y
);

    localparam [2:0] M_MUL    = 3'b000;
    localparam [2:0] M_MULH   = 3'b001;
    localparam [2:0] M_MULHSU = 3'b010;
    localparam [2:0] M_MULHU  = 3'b011;
    localparam [2:0] M_DIV    = 3'b100;
    localparam [2:0] M_DIVU   = 3'b101;
    localparam [2:0] M_REM    = 3'b110;
    localparam [2:0] M_REMU   = 3'b111;

    wire signed [63:0] sa = {{32{a[31]}}, a};
    wire signed [63:0] sb = {{32{b[31]}}, b};
    wire        [63:0] ua = {32'd0, a};
    wire        [63:0] ub = {32'd0, b};

    wire signed [63:0] prod_ss = sa * sb;
    wire signed [63:0] prod_su = sa * $signed(ub);
    wire        [63:0] prod_uu = ua * ub;

    always @(*) begin
        case (mul_op)
            M_MUL   : y = prod_uu[31:0];
            M_MULH  : y = prod_ss[63:32];
            M_MULHSU: y = prod_su[63:32];
            M_MULHU : y = prod_uu[63:32];
            M_DIV   : begin
                if (b == 32'd0)
                    y = 32'hFFFF_FFFF;                          // RISC-V 规范：除 0 返回 -1
                else if (a == 32'h8000_0000 && b == 32'hFFFF_FFFF)
                    y = 32'h8000_0000;                          // RISC-V 规范：-2^31 / -1 溢出返回 -2^31
                else
                    y = $signed(a) / $signed(b);
            end
            M_DIVU  : begin
                if (b == 32'd0)
                    y = 32'hFFFF_FFFF;
                else
                    y = a / b;
            end
            M_REM   : begin
                if (b == 32'd0)
                    y = a;                                      // RISC-V 规范：除 0 余数为被除数
                else if (a == 32'h8000_0000 && b == 32'hFFFF_FFFF)
                    y = 32'd0;
                else
                    y = $signed(a) % $signed(b);
            end
            M_REMU  : begin
                if (b == 32'd0)
                    y = a;
                else
                    y = a % b;
            end
            default : y = 32'd0;
        endcase
    end

endmodule
````

## `rtl/pc.v`

````verilog
//==========================================================
// 文件名  : pc.v
// 模块名  : pc
// 功能    : 32 位程序计数器，异步低有效复位，支持 halt 停机保持
// 日期    : 2026-12-15
// 接口版本: v2.0（docs/interface.md §2.1）
//==========================================================
`timescale 1ns / 1ps

module pc (
    input  wire        clk,
    input  wire        rst_n,
    input  wire        halt,
    input  wire [31:0] pc_next,
    output reg  [31:0] pc
);

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            pc <= 32'd0;
        end else if (!halt) begin
            pc <= pc_next;
        end
    end

endmodule
````

## `rtl/regfile.v`

````verilog
//==========================================================
// 文件名  : regfile.v
// 模块名  : regfile
// 功能    : 32 x 32 位寄存器堆，两路组合读、一路时序写
// 作者    : 员工四（独立全流程）
// 日期    : 2026-12-01
// 接口版本: v1.0（docs/interface.md §2.5）
// 说明    : x0 双保护：读 rs==0 返回 0；写 rd==0 直接丢弃。
//           两处缺一不可：只保护读，x0 会被写脏；只保护写，读侧仍是未知。
//
//----------------------------------------------------------
// 为什么是「2 个读口 + 1 个写口」——端口数不是随便定的，是数出来的
//
//   端口数 = 所有指令里「同一拍最多同时访问几次」
//
//   指令            同时读   同时写
//   add/sub/and/or    2        1     （rs1、rs2 → rd）
//   addi              1        1
//   lw                1        1
//   sw                2        0     （读地址、读要存的数，不写回）
//   beq / bne         2        0
//   jal               0        1     （只写返回地址 PC+4）
//   ----------------------------------------------------
//   最大值            2        1
//
// 所以 2 读 1 写刚好够，多一个都是浪费：
//   · 读口 = 一个 32 选 1 多路选择器，纯组合，便宜；
//   · 写口 = 5→32 译码 + 32 根数据线扇出 + 沿同步，比读口贵得多；
//   · 更关键的是「没有指令需要」，加了也没有用武之地。
//
// 为什么不能只留 1 个读口、一拍读两次？
//   因为这是单周期：ALU 的 A、B 两个口必须「同一时刻」都有值。
//   分两拍读就变成多周期架构，整个设计的立论就没了。
//
// 一个副作用（答辩可以主动说）：
//   addi 的 rs2 字段其实是立即数的低位，会被当成寄存器号读出一个垃圾值。
//   但因为 alu_b_sel=1 让 B 口选立即数，这个垃圾值根本进不了 ALU——
//   属于「读了但被丢弃」，无害。看波形时 rs2_data 有值是正常的。
//==========================================================
`timescale 1ns / 1ps

module regfile (
    input  wire        clk,
    input  wire        reg_we,
    input  wire [4:0]  rs1,
    input  wire [4:0]  rs2,
    input  wire [4:0]  rd,
    input  wire [31:0] wdata,
    output wire [31:0] rs1_data,
    output wire [31:0] rs2_data
);

    reg [31:0] regs [0:31];

    integer i;

    initial begin
        for (i = 0; i < 32; i = i + 1) begin
            regs[i] = 32'd0;
        end
    end

    // 读：组合，rs==0 直接给 0
    assign rs1_data = (rs1 == 5'd0) ? 32'd0 : regs[rs1];
    assign rs2_data = (rs2 == 5'd0) ? 32'd0 : regs[rs2];

    // 写：上升沿，rd==0 丢弃
    always @(posedge clk) begin
        if (reg_we && (rd != 5'd0)) begin
            regs[rd] <= wdata;
        end
    end

endmodule
````

## `tb/tb_alu.v`

````verilog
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
````

## `tb/tb_branch_unit.v`

````verilog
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
````

## `tb/tb_cpu_rv32i_alu_u.v`

````verilog
//==========================================================
// 文件名  : tb_cpu_rv32i_alu_u.v
// 功能    : 整机测试 RV32I 全部 19 条 R/I 运算指令 + lui/auipc + fence + ebreak 停机
//==========================================================
`timescale 1ns / 1ps

module tb_cpu_rv32i_alu_u;
    reg         clk, rst_n;
    wire [31:0] pc, instr, alu_y, mem_addr, mem_wdata, mem_rdata;
    wire        mem_we;
    integer     errors, idx;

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

    function [31:0] enc_u;
        input [19:0] imm20; input [4:0] rd; input [6:0] op;
        enc_u = {imm20, rd, op};
    endfunction

    task chk_reg;
        input [4:0]   r;
        input [31:0]  exp;
        input [127:0] tag;
        begin
            if (u_cpu.u_regfile.regs[r] !== exp) begin
                $display("FAIL [%0s]: x%0d=0x%08h exp=0x%08h", tag, r, u_cpu.u_regfile.regs[r], exp);
                errors = errors + 1;
            end
        end
    endtask

    initial begin
        errors = 0;
        idx = 0;
        // 0x00: lui x1, 0x80000          -> x1 = 0x8000_0000 (-2^31)
        u_cpu.u_imem.mem[idx] = enc_u(20'h80000, 5'd1, 7'b0110111); idx = idx + 1;
        // 0x04: auipc x2, 0x00001        -> x2 = 0x0000_0004 + 0x0000_1000 = 0x0000_1004
        u_cpu.u_imem.mem[idx] = enc_u(20'h00001, 5'd2, 7'b0010111); idx = idx + 1;
        // 0x08: addi x3, x0, -1          -> x3 = 0xFFFF_FFFF (-1)
        u_cpu.u_imem.mem[idx] = enc_i(12'hFFF, 5'd0, 3'b000, 5'd3, 7'b0010011); idx = idx + 1;
        // 0x0C: addi x4, x0, 1           -> x4 = 1
        u_cpu.u_imem.mem[idx] = enc_i(12'h001, 5'd0, 3'b000, 5'd4, 7'b0010011); idx = idx + 1;
        // 0x10: slti x5, x3, 1           -> (-1 < 1) = 1
        u_cpu.u_imem.mem[idx] = enc_i(12'h001, 5'd3, 3'b010, 5'd5, 7'b0010011); idx = idx + 1;
        // 0x14: sltiu x6, x3, 1          -> (0xFFFFFFFF < 1) = 0
        u_cpu.u_imem.mem[idx] = enc_i(12'h001, 5'd3, 3'b011, 5'd6, 7'b0010011); idx = idx + 1;
        // 0x18: xori x7, x3, 0x0F0       -> 0xFFFF_FF0F
        u_cpu.u_imem.mem[idx] = enc_i(12'h0F0, 5'd3, 3'b100, 5'd7, 7'b0010011); idx = idx + 1;
        // 0x1C: ori x8, x4, 0x0A0        -> 0x0000_00A1
        u_cpu.u_imem.mem[idx] = enc_i(12'h0A0, 5'd4, 3'b110, 5'd8, 7'b0010011); idx = idx + 1;
        // 0x20: andi x9, x8, 0x00F       -> 0x0000_0001
        u_cpu.u_imem.mem[idx] = enc_i(12'h00F, 5'd8, 3'b111, 5'd9, 7'b0010011); idx = idx + 1;
        // 0x24: slli x10, x4, 4          -> 0x0000_0010
        u_cpu.u_imem.mem[idx] = enc_i(12'h004, 5'd4, 3'b001, 5'd10, 7'b0010011); idx = idx + 1;
        // 0x28: srli x11, x1, 4          -> 0x0800_0000 (逻辑右移补 0)
        u_cpu.u_imem.mem[idx] = enc_i(12'h004, 5'd1, 3'b101, 5'd11, 7'b0010011); idx = idx + 1;
        // 0x2C: srai x12, x1, 4          -> 0xF800_0000 (算术右移补 1)
        u_cpu.u_imem.mem[idx] = enc_i(12'h404, 5'd1, 3'b101, 5'd12, 7'b0010011); idx = idx + 1;
        // 0x30: addi x13, x0, 36         -> x13 = 36 (低5位=4, 测移位量截断)
        u_cpu.u_imem.mem[idx] = enc_i(12'h024, 5'd0, 3'b000, 5'd13, 7'b0010011); idx = idx + 1;
        // 0x34: sll x14, x4, x13         -> 1 << 4 = 16
        u_cpu.u_imem.mem[idx] = enc_r(7'b0000000, 5'd13, 5'd4, 3'b001, 5'd14); idx = idx + 1;
        // 0x38: srl x15, x1, x13         -> 0x0800_0000
        u_cpu.u_imem.mem[idx] = enc_r(7'b0000000, 5'd13, 5'd1, 3'b101, 5'd15); idx = idx + 1;
        // 0x3C: sra x16, x1, x13         -> 0xF800_0000
        u_cpu.u_imem.mem[idx] = enc_r(7'b0100000, 5'd13, 5'd1, 3'b101, 5'd16); idx = idx + 1;
        // 0x40: slt x17, x3, x4          -> (-1 < 1) = 1
        u_cpu.u_imem.mem[idx] = enc_r(7'b0000000, 5'd4, 5'd3, 3'b010, 5'd17); idx = idx + 1;
        // 0x44: sltu x18, x3, x4         -> (0xFFFFFFFF < 1) = 0
        u_cpu.u_imem.mem[idx] = enc_r(7'b0000000, 5'd4, 5'd3, 3'b011, 5'd18); idx = idx + 1;
        // 0x48: xor x19, x8, x7          -> 0x0000_00A1 ^ 0xFFFF_FF0F = 0xFFFF_FFAE
        u_cpu.u_imem.mem[idx] = enc_r(7'b0000000, 5'd7, 5'd8, 3'b100, 5'd19); idx = idx + 1;
        // 0x4C: add x20, x10, x14        -> 16 + 16 = 32
        u_cpu.u_imem.mem[idx] = enc_r(7'b0000000, 5'd14, 5'd10, 3'b000, 5'd20); idx = idx + 1;
        // 0x50: sub x21, x14, x4         -> 16 - 1 = 15
        u_cpu.u_imem.mem[idx] = enc_r(7'b0100000, 5'd4, 5'd14, 3'b000, 5'd21); idx = idx + 1;
        // 0x54: or  x22, x20, x21        -> 32 | 15 = 47 (0x2F)
        u_cpu.u_imem.mem[idx] = enc_r(7'b0000000, 5'd21, 5'd20, 3'b110, 5'd22); idx = idx + 1;
        // 0x58: and x23, x22, x21        -> 47 & 15 = 15 (0x0F)
        u_cpu.u_imem.mem[idx] = enc_r(7'b0000000, 5'd21, 5'd22, 3'b111, 5'd23); idx = idx + 1;
        // 0x5C: fence (nop)
        u_cpu.u_imem.mem[idx] = 32'h0FF0_000F; idx = idx + 1;
        // 0x60: ebreak (halt! PC 应定格在 0x60，不执行后面指令)
        u_cpu.u_imem.mem[idx] = 32'h0010_0073; idx = idx + 1;
        // 0x64: addi x24, x0, 99 (不应被执行)
        u_cpu.u_imem.mem[idx] = enc_i(12'h063, 5'd0, 3'b000, 5'd24, 7'b0010011); idx = idx + 1;

        rst_n = 1'b0;
        #22;
        rst_n = 1'b1;

        repeat (35) @(posedge clk);
        #1;

        chk_reg(5'd1,  32'h8000_0000, "lui");
        chk_reg(5'd2,  32'h0000_1004, "auipc");
        chk_reg(5'd5,  32'h0000_0001, "slti");
        chk_reg(5'd6,  32'h0000_0000, "sltiu");
        chk_reg(5'd7,  32'hFFFF_FF0F, "xori");
        chk_reg(5'd8,  32'h0000_00A1, "ori");
        chk_reg(5'd9,  32'h0000_0001, "andi");
        chk_reg(5'd10, 32'h0000_0010, "slli");
        chk_reg(5'd11, 32'h0800_0000, "srli");
        chk_reg(5'd12, 32'hF800_0000, "srai");
        chk_reg(5'd14, 32'h0000_0010, "sll");
        chk_reg(5'd15, 32'h0800_0000, "srl");
        chk_reg(5'd16, 32'hF800_0000, "sra");
        chk_reg(5'd17, 32'h0000_0001, "slt");
        chk_reg(5'd18, 32'h0000_0000, "sltu");
        chk_reg(5'd19, 32'hFFFF_FFAE, "xor");
        chk_reg(5'd20, 32'h0000_0020, "add");
        chk_reg(5'd21, 32'h0000_000F, "sub");
        chk_reg(5'd22, 32'h0000_002F, "or");
        chk_reg(5'd23, 32'h0000_000F, "and");
        chk_reg(5'd24, 32'h0000_0000, "ebreak_skip");
        if (pc !== 32'h0000_0060) begin
            $display("FAIL [ebreak_halt]: pc=0x%08h exp=0x00000060", pc);
            errors = errors + 1;
        end

        if (errors == 0)
            $display("=== tb_cpu_rv32i_alu_u PASS: 0 error ===");
        else
            $display("=== tb_cpu_rv32i_alu_u FAIL: %0d error ===", errors);
        $finish;
    end
endmodule
````

## `tb/tb_cpu_rv32i_ctrl.v`

````verilog
//==========================================================
// 文件名  : tb_cpu_rv32i_ctrl.v
// 功能    : 整机测试 RV32I 全部 6 种分支 + jal + jalr（含奇数地址清零）+ ecall 停机
//==========================================================
`timescale 1ns / 1ps

module tb_cpu_rv32i_ctrl;
    reg         clk, rst_n;
    wire [31:0] pc, instr, alu_y, mem_addr, mem_wdata, mem_rdata;
    wire        mem_we;
    integer     errors, idx;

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

    function [31:0] enc_i;
        input [11:0] imm; input [4:0] rs1; input [2:0] f3; input [4:0] rd; input [6:0] op;
        enc_i = {imm, rs1, f3, rd, op};
    endfunction

    function [31:0] enc_b;
        input [12:0] imm; input [4:0] rs2, rs1; input [2:0] f3;
        enc_b = {imm[12], imm[10:5], rs2, rs1, f3, imm[4:1], imm[11], 7'b1100011};
    endfunction

    task chk_reg;
        input [4:0]   r;
        input [31:0]  exp;
        input [127:0] tag;
        begin
            if (u_cpu.u_regfile.regs[r] !== exp) begin
                $display("FAIL [%0s]: x%0d=0x%08h exp=0x%08h", tag, r, u_cpu.u_regfile.regs[r], exp);
                errors = errors + 1;
            end
        end
    endtask

    initial begin
        errors = 0;
        idx = 0;
        // 0x00: addi x1, x0, -1  (0xFFFF_FFFF)
        u_cpu.u_imem.mem[idx] = enc_i(12'hFFF, 5'd0, 3'b000, 5'd1, 7'b0010011); idx = idx + 1;
        // 0x04: addi x2, x0, 1
        u_cpu.u_imem.mem[idx] = enc_i(12'h001, 5'd0, 3'b000, 5'd2, 7'b0010011); idx = idx + 1;
        // 0x08: blt x1, x2, +8   (有符号 -1 < 1, 应跳到 0x10, 跳过 0x0C)
        u_cpu.u_imem.mem[idx] = enc_b(13'd8, 5'd2, 5'd1, 3'b100); idx = idx + 1;
        // 0x0C: addi x10, x0, 99 (应被跳过)
        u_cpu.u_imem.mem[idx] = enc_i(12'd99, 5'd0, 3'b000, 5'd10, 7'b0010011); idx = idx + 1;
        // 0x10: bltu x1, x2, +8  (无符号 0xFFFFFFFF > 1, 不应跳!)
        u_cpu.u_imem.mem[idx] = enc_b(13'd8, 5'd2, 5'd1, 3'b110); idx = idx + 1;
        // 0x14: addi x11, x0, 11 (应执行)
        u_cpu.u_imem.mem[idx] = enc_i(12'd11, 5'd0, 3'b000, 5'd11, 7'b0010011); idx = idx + 1;
        // 0x18: bge x2, x1, +8   (有符号 1 >= -1, 应跳到 0x20)
        u_cpu.u_imem.mem[idx] = enc_b(13'd8, 5'd1, 5'd2, 3'b101); idx = idx + 1;
        // 0x1C: addi x12, x0, 99 (应被跳过)
        u_cpu.u_imem.mem[idx] = enc_i(12'd99, 5'd0, 3'b000, 5'd12, 7'b0010011); idx = idx + 1;
        // 0x20: bgeu x1, x2, +8  (无符号 0xFFFFFFFF >= 1, 应跳到 0x28)
        u_cpu.u_imem.mem[idx] = enc_b(13'd8, 5'd2, 5'd1, 3'b111); idx = idx + 1;
        // 0x24: addi x13, x0, 99 (应被跳过)
        u_cpu.u_imem.mem[idx] = enc_i(12'd99, 5'd0, 3'b000, 5'd13, 7'b0010011); idx = idx + 1;
        // 0x28: addi x3, x0, 0x39 (0x39 为奇数! 测 jalr 最低位清零 -> 跳到 0x38)
        u_cpu.u_imem.mem[idx] = enc_i(12'h039, 5'd0, 3'b000, 5'd3, 7'b0010011); idx = idx + 1;
        // 0x2C: jalr x5, 0(x3)   (x5 = 0x30 返回地址, PC = 0x39 & ~1 = 0x38)
        u_cpu.u_imem.mem[idx] = enc_i(12'h000, 5'd3, 3'b000, 5'd5, 7'b1100111); idx = idx + 1;
        // 0x30: addi x15, x0, 55 (子程序 jalr 返回点!)
        u_cpu.u_imem.mem[idx] = enc_i(12'd55, 5'd0, 3'b000, 5'd15, 7'b0010011); idx = idx + 1;
        // 0x34: ecall            (停机! PC 定格在 0x34)
        u_cpu.u_imem.mem[idx] = 32'h0000_0073; idx = idx + 1;
        // 0x38: addi x14, x0, 44 (子程序体)
        u_cpu.u_imem.mem[idx] = enc_i(12'd44, 5'd0, 3'b000, 5'd14, 7'b0010011); idx = idx + 1;
        // 0x3C: jalr x0, 0(x5)   (返回 0x30, 且 x0 不写回)
        u_cpu.u_imem.mem[idx] = enc_i(12'h000, 5'd5, 3'b000, 5'd0, 7'b1100111); idx = idx + 1;

        rst_n = 1'b0;
        #22;
        rst_n = 1'b1;

        repeat (30) @(posedge clk);
        #1;

        chk_reg(5'd10, 32'd0,  "blt_taken_skip");
        chk_reg(5'd11, 32'd11, "bltu_not_taken");
        chk_reg(5'd12, 32'd0,  "bge_taken_skip");
        chk_reg(5'd13, 32'd0,  "bgeu_taken_skip");
        chk_reg(5'd5,  32'h30, "jalr_link_addr");
        chk_reg(5'd14, 32'd44, "jalr_subroutine_ran");
        chk_reg(5'd15, 32'd55, "jalr_return_ran");
        chk_reg(5'd0,  32'd0,  "x0_still_zero");
        if (pc !== 32'h0000_0034) begin
            $display("FAIL [ecall_halt]: pc=0x%08h exp=0x00000034", pc);
            errors = errors + 1;
        end

        if (errors == 0)
            $display("=== tb_cpu_rv32i_ctrl PASS: 0 error ===");
        else
            $display("=== tb_cpu_rv32i_ctrl FAIL: %0d error ===", errors);
        $finish;
    end
endmodule
````

## `tb/tb_cpu_rv32i_mem.v`

````verilog
//==========================================================
// 文件名  : tb_cpu_rv32i_mem.v
// 功能    : 整机测试 RV32I 全部 8 条访存指令（sb/sh/sw + lb/lh/lw/lbu/lhu）
//==========================================================
`timescale 1ns / 1ps

module tb_cpu_rv32i_mem;
    reg         clk, rst_n;
    wire [31:0] pc, instr, alu_y, mem_addr, mem_wdata, mem_rdata;
    wire        mem_we;
    integer     errors, idx;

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

    function [31:0] enc_i;
        input [11:0] imm; input [4:0] rs1; input [2:0] f3; input [4:0] rd; input [6:0] op;
        enc_i = {imm, rs1, f3, rd, op};
    endfunction

    function [31:0] enc_s;
        input [11:0] imm; input [4:0] rs2, rs1; input [2:0] f3;
        enc_s = {imm[11:5], rs2, rs1, f3, imm[4:0], 7'b0100011};
    endfunction

    function [31:0] enc_u;
        input [19:0] imm20; input [4:0] rd; input [6:0] op;
        enc_u = {imm20, rd, op};
    endfunction

    task chk_reg;
        input [4:0]   r;
        input [31:0]  exp;
        input [127:0] tag;
        begin
            if (u_cpu.u_regfile.regs[r] !== exp) begin
                $display("FAIL [%0s]: x%0d=0x%08h exp=0x%08h", tag, r, u_cpu.u_regfile.regs[r], exp);
                errors = errors + 1;
            end
        end
    endtask

    initial begin
        errors = 0;
        idx = 0;
        // 构造 x1 = 0x1122_3344
        u_cpu.u_imem.mem[idx] = enc_u(20'h11223, 5'd1, 7'b0110111); idx = idx + 1;
        u_cpu.u_imem.mem[idx] = enc_i(12'h344,   5'd1, 3'b000, 5'd1, 7'b0010011); idx = idx + 1;
        // sw x1, 0(x0) -> mem[0] = 0x1122_3344
        u_cpu.u_imem.mem[idx] = enc_s(12'h000, 5'd1, 5'd0, 3'b010); idx = idx + 1;
        // x2 = 0x0000_00AA; sb x2, 1(x0) -> mem[0] = 0x1122_AA44
        u_cpu.u_imem.mem[idx] = enc_i(12'h0AA, 5'd0, 3'b000, 5'd2, 7'b0010011); idx = idx + 1;
        u_cpu.u_imem.mem[idx] = enc_s(12'h001, 5'd2, 5'd0, 3'b000); idx = idx + 1;
        // x3 = 0x0000_8001 (lui 0x8 + addi 1); sh x3, 2(x0) -> mem[0] = 0x8001_AA44
        u_cpu.u_imem.mem[idx] = enc_u(20'h00008, 5'd3, 7'b0110111); idx = idx + 1;
        u_cpu.u_imem.mem[idx] = enc_i(12'h001,   5'd3, 3'b000, 5'd3, 7'b0010011); idx = idx + 1;
        u_cpu.u_imem.mem[idx] = enc_s(12'h002, 5'd3, 5'd0, 3'b001); idx = idx + 1;
        // lw  x4, 0(x0) -> 0x8001_AA44
        u_cpu.u_imem.mem[idx] = enc_i(12'h000, 5'd0, 3'b010, 5'd4, 7'b0000011); idx = idx + 1;
        // lb  x5, 1(x0) -> 0xFFFF_FFAA (符号扩展)
        u_cpu.u_imem.mem[idx] = enc_i(12'h001, 5'd0, 3'b000, 5'd5, 7'b0000011); idx = idx + 1;
        // lbu x6, 1(x0) -> 0x0000_00AA (零扩展)
        u_cpu.u_imem.mem[idx] = enc_i(12'h001, 5'd0, 3'b100, 5'd6, 7'b0000011); idx = idx + 1;
        // lb  x7, 0(x0) -> 0x0000_0044 (正字节)
        u_cpu.u_imem.mem[idx] = enc_i(12'h000, 5'd0, 3'b000, 5'd7, 7'b0000011); idx = idx + 1;
        // lh  x8, 2(x0) -> 0xFFFF_8001 (负半字符号扩展)
        u_cpu.u_imem.mem[idx] = enc_i(12'h002, 5'd0, 3'b001, 5'd8, 7'b0000011); idx = idx + 1;
        // lhu x9, 2(x0) -> 0x0000_8001 (无符号半字零扩展)
        u_cpu.u_imem.mem[idx] = enc_i(12'h002, 5'd0, 3'b101, 5'd9, 7'b0000011); idx = idx + 1;
        // ebreak
        u_cpu.u_imem.mem[idx] = 32'h0010_0073; idx = idx + 1;

        rst_n = 1'b0;
        #22;
        rst_n = 1'b1;

        repeat (25) @(posedge clk);
        #1;

        chk_reg(5'd4, 32'h8001_AA44, "lw_after_sb_sh");
        chk_reg(5'd5, 32'hFFFF_FFAA, "lb_neg");
        chk_reg(5'd6, 32'h0000_00AA, "lbu_neg");
        chk_reg(5'd7, 32'h0000_0044, "lb_pos");
        chk_reg(5'd8, 32'hFFFF_8001, "lh_neg");
        chk_reg(5'd9, 32'h0000_8001, "lhu_neg");

        if (errors == 0)
            $display("=== tb_cpu_rv32i_mem PASS: 0 error ===");
        else
            $display("=== tb_cpu_rv32i_mem FAIL: %0d error ===", errors);
        $finish;
    end
endmodule
````

## `tb/tb_cpu_rv32im_c_demo.v`

````verilog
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
````

## `tb/tb_cpu_rv32m.v`

````verilog
//==========================================================
// 文件名  : tb_cpu_rv32m.v
// 功能    : 整机测试 RV32M 全部 8 条乘除法指令（含除 0 与溢出边界）
//==========================================================
`timescale 1ns / 1ps

module tb_cpu_rv32m;
    reg         clk, rst_n;
    wire [31:0] pc, instr, alu_y, mem_addr, mem_wdata, mem_rdata;
    wire        mem_we;
    integer     errors, idx;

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

    function [31:0] enc_m;
        input [4:0] rs2, rs1; input [2:0] f3; input [4:0] rd;
        enc_m = {7'b0000001, rs2, rs1, f3, rd, 7'b0110011};
    endfunction

    function [31:0] enc_i;
        input [11:0] imm; input [4:0] rs1; input [2:0] f3; input [4:0] rd;
        enc_i = {imm, rs1, f3, rd, 7'b0010011};
    endfunction

    function [31:0] enc_u;
        input [19:0] imm20; input [4:0] rd;
        enc_u = {imm20, rd, 7'b0110111};
    endfunction

    task chk_reg;
        input [4:0]   r;
        input [31:0]  exp;
        input [127:0] tag;
        begin
            if (u_cpu.u_regfile.regs[r] !== exp) begin
                $display("FAIL [%0s]: x%0d=0x%08h exp=0x%08h", tag, r, u_cpu.u_regfile.regs[r], exp);
                errors = errors + 1;
            end
        end
    endtask

    initial begin
        errors = 0;
        idx = 0;
        // x1 = -1 (0xFFFF_FFFF), x2 = 2, x3 = 0x8000_0000 (-2^31), x4 = -20, x5 = 3
        u_cpu.u_imem.mem[idx] = enc_i(12'hFFF, 5'd0, 3'b000, 5'd1); idx = idx + 1;
        u_cpu.u_imem.mem[idx] = enc_i(12'h002, 5'd0, 3'b000, 5'd2); idx = idx + 1;
        u_cpu.u_imem.mem[idx] = enc_u(20'h80000, 5'd3);             idx = idx + 1;
        u_cpu.u_imem.mem[idx] = enc_i(12'hFEC, 5'd0, 3'b000, 5'd4); idx = idx + 1;
        u_cpu.u_imem.mem[idx] = enc_i(12'h003, 5'd0, 3'b000, 5'd5); idx = idx + 1;
        // mul x6, x4, x5      -> -20 * 3 = -60 (0xFFFF_FFC4)
        u_cpu.u_imem.mem[idx] = enc_m(5'd5, 5'd4, 3'b000, 5'd6);    idx = idx + 1;
        // mulh x7, x3, x3     -> (-2^31)*(-2^31) high32 = 0x4000_0000
        u_cpu.u_imem.mem[idx] = enc_m(5'd3, 5'd3, 3'b001, 5'd7);    idx = idx + 1;
        // mulhsu x8, x1, x1   -> (-1)*0xFFFFFFFF high32 = 0xFFFF_FFFF
        u_cpu.u_imem.mem[idx] = enc_m(5'd1, 5'd1, 3'b010, 5'd8);    idx = idx + 1;
        // mulhu x9, x1, x1    -> 0xFFFFFFFF*0xFFFFFFFF high32 = 0xFFFF_FFFE
        u_cpu.u_imem.mem[idx] = enc_m(5'd1, 5'd1, 3'b011, 5'd9);    idx = idx + 1;
        // div x10, x4, x5     -> -20 / 3 = -6 (0xFFFF_FFFA)
        u_cpu.u_imem.mem[idx] = enc_m(5'd5, 5'd4, 3'b100, 5'd10);   idx = idx + 1;
        // div x11, x3, x1     -> -2^31 / -1 溢出 = 0x8000_0000
        u_cpu.u_imem.mem[idx] = enc_m(5'd1, 5'd3, 3'b100, 5'd11);   idx = idx + 1;
        // divu x12, x1, x2    -> 0xFFFFFFFF / 2 = 0x7FFF_FFFF
        u_cpu.u_imem.mem[idx] = enc_m(5'd2, 5'd1, 3'b101, 5'd12);   idx = idx + 1;
        // rem x13, x4, x5     -> -20 % 3 = -2 (0xFFFF_FFFE)
        u_cpu.u_imem.mem[idx] = enc_m(5'd5, 5'd4, 3'b110, 5'd13);   idx = idx + 1;
        // remu x14, x1, x2    -> 0xFFFFFFFF % 2 = 1
        u_cpu.u_imem.mem[idx] = enc_m(5'd2, 5'd1, 3'b111, 5'd14);   idx = idx + 1;
        // div x15, x5, x0     -> 除 0 = 0xFFFF_FFFF
        u_cpu.u_imem.mem[idx] = enc_m(5'd0, 5'd5, 3'b100, 5'd15);   idx = idx + 1;
        // remu x16, x5, x0    -> 除 0 余数 = 3
        u_cpu.u_imem.mem[idx] = enc_m(5'd0, 5'd5, 3'b111, 5'd16);   idx = idx + 1;
        // ebreak
        u_cpu.u_imem.mem[idx] = 32'h0010_0073;                      idx = idx + 1;

        rst_n = 1'b0;
        #22;
        rst_n = 1'b1;

        repeat (25) @(posedge clk);
        #1;

        chk_reg(5'd6,  32'hFFFF_FFC4, "mul");
        chk_reg(5'd7,  32'h4000_0000, "mulh");
        chk_reg(5'd8,  32'hFFFF_FFFF, "mulhsu");
        chk_reg(5'd9,  32'hFFFF_FFFE, "mulhu");
        chk_reg(5'd10, 32'hFFFF_FFFA, "div");
        chk_reg(5'd11, 32'h8000_0000, "div_overflow");
        chk_reg(5'd12, 32'h7FFF_FFFF, "divu");
        chk_reg(5'd13, 32'hFFFF_FFFE, "rem");
        chk_reg(5'd14, 32'h0000_0001, "remu");
        chk_reg(5'd15, 32'hFFFF_FFFF, "div_zero");
        chk_reg(5'd16, 32'h0000_0003, "remu_zero");

        if (errors == 0)
            $display("=== tb_cpu_rv32m PASS: 0 error ===");
        else
            $display("=== tb_cpu_rv32m FAIL: %0d error ===", errors);
        $finish;
    end
endmodule
````

## `tb/tb_cpu_top.v`

````verilog
//==========================================================
// 文件名  : tb_cpu_top.v
// 模块名  : tb_cpu_top
// 功能    : 顶层集成测试（第 2 周验收）：跑 addi / addi / add / sw
// 作者    : 员工四（独立全流程）
// 日期    : 2026-12-01
//
// 阶段说明（重要）：
//   骨架阶段本 tb 期望「pc 恒 0」；pc.v 填入真实逻辑后该期望自然失效，
//   按文件头原注升级为「每个 posedge 加 4」。这不是为了让仿真变绿改期望，
//   而是阶段从「空壳」进入「真跑程序」后的正常修改。
//
// 判据：x1=5, x2=3, x3=8, dmem[0]=8, pc 顺序推进
//==========================================================
`timescale 1ns / 1ps

module tb_cpu_top;

    reg clk;
    reg rst_n;

    wire [31:0] pc;
    wire [31:0] instr;
    wire [31:0] alu_y;
    wire        mem_we;
    wire [31:0] mem_addr;
    wire [31:0] mem_wdata;
    wire [31:0] mem_rdata;

    integer err_cnt;
    integer i;
    reg [31:0] prev_pc;

    cpu_top u_cpu_top (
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

    task check_reg;
        input [4:0]  idx;
        input [31:0] exp;
        begin
            if (u_cpu_top.u_regfile.regs[idx] !== exp) begin
                $display("FAIL: x%0d = 0x%08X, exp 0x%08X", idx, u_cpu_top.u_regfile.regs[idx], exp);
                err_cnt = err_cnt + 1;
            end else begin
                $display("PASS: x%0d = 0x%08X", idx, u_cpu_top.u_regfile.regs[idx]);
            end
        end
    endtask

    task check_mem;
        input [5:0]  idx;
        input [31:0] exp;
        begin
            if (u_cpu_top.u_dmem.mem[idx] !== exp) begin
                $display("FAIL: mem[%0d] = 0x%08X, exp 0x%08X", idx, u_cpu_top.u_dmem.mem[idx], exp);
                err_cnt = err_cnt + 1;
            end else begin
                $display("PASS: mem[%0d] = 0x%08X", idx, u_cpu_top.u_dmem.mem[idx]);
            end
        end
    endtask

    initial begin
        $dumpfile("tb_cpu_top.vcd");
        $dumpvars(0, tb_cpu_top);

        err_cnt = 0;
        rst_n   = 1'b0;

        // 等所有 #0 initial 跑完再灌程序
        #1;
        $readmemh("prog/w2_add_sw.hex", u_cpu_top.u_imem.mem, 0, 4);
        $display("已加载 prog/w2_add_sw.hex");

        #99;
        // 检查 1：复位期间 pc = 0
        if (pc !== 32'd0) begin
            $display("FAIL: 复位期间 pc = 0x%08X, exp 0", pc);
            err_cnt = err_cnt + 1;
        end else begin
            $display("PASS: 复位期间 pc = 0");
        end

        // 检查 2：clk / rst_n / pc 无 X
        if (((^clk) === 1'bx) || ((^rst_n) === 1'bx) || ((^pc) === 1'bx)) begin
            $display("FAIL: clk/rst_n/pc 有 X   clk=%b rst_n=%b pc=0x%08X", clk, rst_n, pc);
            err_cnt = err_cnt + 1;
        end else begin
            $display("PASS: clk / rst_n / pc 无 X");
        end

        @(negedge clk);
        rst_n = 1'b1;
        $display("---- rst_n 已释放，开始执行 W2 程序 ----");

        // 检查 3：前 8 拍 pc 每拍 +4（W2 没有分支）
        prev_pc = pc;
        for (i = 0; i < 8; i = i + 1) begin
            @(negedge clk);
            if (i > 0 && pc !== prev_pc + 32'd4) begin
                $display("FAIL: 第 %0d 拍 pc=0x%08X，上一拍 0x%08X，期望 +4", i, pc, prev_pc);
                err_cnt = err_cnt + 1;
            end
            prev_pc = pc;
        end
        $display("PASS: pc 前 8 拍顺序 +4，末值 = 0x%08X", pc);

        // 检查 4：程序结果
        check_reg(5'd1, 32'd5);
        check_reg(5'd2, 32'd3);
        check_reg(5'd3, 32'd8);
        check_mem(6'd0, 32'd8);
        check_reg(5'd0, 32'd0);         // x0 双保护

        if (err_cnt == 0)
            $display("=== tb_cpu_top PASS: 0 error ===");
        else
            $display("=== tb_cpu_top FAIL: %0d error ===", err_cnt);

        $finish;
    end

    // 逐拍日志：在 negedge 打印，此时组合逻辑已稳定
    always @(negedge clk) begin
        if (rst_n) begin
            $display("t=%0t  pc=0x%08X instr=0x%08X alu_y=0x%08X mem_we=%b mem_addr=0x%08X mem_wdata=0x%08X mem_rdata=0x%08X",
                     $time, pc, instr, alu_y, mem_we, mem_addr, mem_wdata, mem_rdata);
        end
    end

endmodule
````

## `tb/tb_cpu_w3_sum.v`

````verilog
//==========================================================
// 文件名  : tb_cpu_w3_sum.v
// 模块名  : tb_cpu_w3_sum
// 功能    : 第 3 周验收：1 + 2 + ... + 10 = 55，验证 bne 循环回跳
// 作者    : 员工四（独立全流程）
// 日期    : 2026-12-01
// 判据    : x1 = 55, dmem[0] = 55, pc 至少两次经过 0x0C（循环体）
//==========================================================
`timescale 1ns / 1ps

module tb_cpu_w3_sum;

    reg clk;
    reg rst_n;

    wire [31:0] pc;
    wire [31:0] instr;
    wire [31:0] alu_y;
    wire        mem_we;
    wire [31:0] mem_addr;
    wire [31:0] mem_wdata;
    wire [31:0] mem_rdata;

    integer err_cnt;
    integer i;
    integer loop_visits;

    cpu_top u_cpu_top (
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

    task check_reg;
        input [4:0]  idx;
        input [31:0] exp;
        begin
            if (u_cpu_top.u_regfile.regs[idx] !== exp) begin
                $display("FAIL: x%0d = 0x%08X, exp 0x%08X", idx, u_cpu_top.u_regfile.regs[idx], exp);
                err_cnt = err_cnt + 1;
            end else begin
                $display("PASS: x%0d = 0x%08X", idx, u_cpu_top.u_regfile.regs[idx]);
            end
        end
    endtask

    task check_mem;
        input [5:0]  idx;
        input [31:0] exp;
        begin
            if (u_cpu_top.u_dmem.mem[idx] !== exp) begin
                $display("FAIL: mem[%0d] = 0x%08X, exp 0x%08X", idx, u_cpu_top.u_dmem.mem[idx], exp);
                err_cnt = err_cnt + 1;
            end else begin
                $display("PASS: mem[%0d] = 0x%08X", idx, u_cpu_top.u_dmem.mem[idx]);
            end
        end
    endtask

    // 数一数 pc 落在循环入口 0x0C 的次数：正常应为 10 次
    always @(posedge clk) begin
        if (rst_n && (pc == 32'h0000_000C)) begin
            loop_visits = loop_visits + 1;
        end
    end

    initial begin
        $dumpfile("tb_cpu_w3_sum.vcd");
        $dumpvars(0, tb_cpu_w3_sum);

        err_cnt     = 0;
        loop_visits = 0;
        rst_n       = 1'b0;

        #1;
        $readmemh("prog/w3_sum.hex", u_cpu_top.u_imem.mem, 0, 7);
        $display("已加载 prog/w3_sum.hex");

        #99;
        if (pc !== 32'd0) begin
            $display("FAIL: 复位期间 pc = 0x%08X, exp 0", pc);
            err_cnt = err_cnt + 1;
        end

        @(negedge clk);
        rst_n = 1'b1;
        $display("---- 开始执行 W3 求和程序 ----");

        // 3 条准备 + 10 轮 x 3 条 + 2 条收尾 = 35 拍，跑 45 拍留余量
        repeat (45) @(negedge clk);

        $display("循环入口 0x0C 命中 %0d 次（期望 10）", loop_visits);
        if (loop_visits !== 10) begin
            $display("FAIL: 循环次数不对");
            err_cnt = err_cnt + 1;
        end

        check_reg(5'd1, 32'd55);
        check_mem(6'd0, 32'd55);

        if (err_cnt == 0)
            $display("=== tb_cpu_w3_sum PASS: 0 error ===");
        else
            $display("=== tb_cpu_w3_sum FAIL: %0d error ===", err_cnt);

        $finish;
    end

    always @(negedge clk) begin
        if (rst_n) begin
            $display("t=%0t  pc=0x%08X instr=0x%08X x1=%0d x2=%0d mem_we=%b",
                     $time, pc, instr, u_cpu_top.u_regfile.regs[1],
                     u_cpu_top.u_regfile.regs[2], mem_we);
        end
    end

endmodule
````

## `tb/tb_cpu_w4_all.v`

````verilog
//==========================================================
// 文件名  : tb_cpu_w4_all.v
// 模块名  : tb_cpu_w4_all
// 功能    : 第 4 周验收：and / or / sub / sw / lw
// 作者    : 员工四（独立全流程）
// 日期    : 2026-12-01
// 判据    : mem[0]=3, mem[1]=15, mem[2]=12, mem[3]=3（第四个地址本次定义）
//           x6=3, x7=15
//==========================================================
`timescale 1ns / 1ps

module tb_cpu_w4_all;

    reg clk;
    reg rst_n;

    wire [31:0] pc;
    wire [31:0] instr;
    wire [31:0] alu_y;
    wire        mem_we;
    wire [31:0] mem_addr;
    wire [31:0] mem_wdata;
    wire [31:0] mem_rdata;

    integer err_cnt;

    cpu_top u_cpu_top (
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

    task check_reg;
        input [4:0]  idx;
        input [31:0] exp;
        begin
            if (u_cpu_top.u_regfile.regs[idx] !== exp) begin
                $display("FAIL: x%0d = 0x%08X, exp 0x%08X", idx, u_cpu_top.u_regfile.regs[idx], exp);
                err_cnt = err_cnt + 1;
            end else begin
                $display("PASS: x%0d = 0x%08X", idx, u_cpu_top.u_regfile.regs[idx]);
            end
        end
    endtask

    task check_mem;
        input [5:0]  idx;
        input [31:0] exp;
        begin
            if (u_cpu_top.u_dmem.mem[idx] !== exp) begin
                $display("FAIL: mem[%0d] = 0x%08X, exp 0x%08X", idx, u_cpu_top.u_dmem.mem[idx], exp);
                err_cnt = err_cnt + 1;
            end else begin
                $display("PASS: mem[%0d] = 0x%08X", idx, u_cpu_top.u_dmem.mem[idx]);
            end
        end
    endtask

    initial begin
        $dumpfile("tb_cpu_w4_all.vcd");
        $dumpvars(0, tb_cpu_w4_all);

        err_cnt = 0;
        rst_n   = 1'b0;

        #1;
        $readmemh("prog/w4_all.hex", u_cpu_top.u_imem.mem, 0, 11);
        $display("已加载 prog/w4_all.hex");

        #99;
        @(negedge clk);
        rst_n = 1'b1;
        $display("---- 开始执行 W4 逻辑/访存程序 ----");

        repeat (20) @(negedge clk);

        check_reg(5'd3, 32'd3);
        check_reg(5'd4, 32'd15);
        check_reg(5'd5, 32'd12);
        check_reg(5'd6, 32'd3);
        check_reg(5'd7, 32'd15);
        check_mem(6'd0, 32'd3);
        check_mem(6'd1, 32'd15);
        check_mem(6'd2, 32'd12);
        check_mem(6'd3, 32'd3);

        if (err_cnt == 0)
            $display("=== tb_cpu_w4_all PASS: 0 error ===");
        else
            $display("=== tb_cpu_w4_all FAIL: %0d error ===", err_cnt);

        $finish;
    end

    always @(negedge clk) begin
        if (rst_n) begin
            $display("t=%0t  pc=0x%08X instr=0x%08X alu_y=0x%08X mem_we=%b mem_addr=0x%08X mem_wdata=0x%08X",
                     $time, pc, instr, alu_y, mem_we, mem_addr, mem_wdata);
        end
    end

endmodule
````

## `tb/tb_cpu_w4_full.v`

````verilog
//==========================================================
// 文件名  : tb_cpu_w4_full.v
// 模块名  : tb_cpu_w4_full
// 功能    : 全指令回归：10 条指令 + 分支命中/不命中 + jal 两条路径
// 作者    : 员工四（独立全流程）
// 日期    : 2026-12-01
// 判据    : 见 prog/w4_full.s 文件头，14 个寄存器 + 7 个内存字
//==========================================================
`timescale 1ns / 1ps

module tb_cpu_w4_full;

    reg clk;
    reg rst_n;

    wire [31:0] pc;
    wire [31:0] instr;
    wire [31:0] alu_y;
    wire        mem_we;
    wire [31:0] mem_addr;
    wire [31:0] mem_wdata;
    wire [31:0] mem_rdata;

    integer err_cnt;

    cpu_top u_cpu_top (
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

    task check_reg;
        input [4:0]  idx;
        input [31:0] exp;
        begin
            if (u_cpu_top.u_regfile.regs[idx] !== exp) begin
                $display("FAIL: x%0d = 0x%08X, exp 0x%08X", idx, u_cpu_top.u_regfile.regs[idx], exp);
                err_cnt = err_cnt + 1;
            end else begin
                $display("PASS: x%0d = 0x%08X", idx, u_cpu_top.u_regfile.regs[idx]);
            end
        end
    endtask

    task check_mem;
        input [5:0]  idx;
        input [31:0] exp;
        begin
            if (u_cpu_top.u_dmem.mem[idx] !== exp) begin
                $display("FAIL: mem[%0d] = 0x%08X, exp 0x%08X", idx, u_cpu_top.u_dmem.mem[idx], exp);
                err_cnt = err_cnt + 1;
            end else begin
                $display("PASS: mem[%0d] = 0x%08X", idx, u_cpu_top.u_dmem.mem[idx]);
            end
        end
    endtask

    initial begin
        $dumpfile("tb_cpu_w4_full.vcd");
        $dumpvars(0, tb_cpu_w4_full);

        err_cnt = 0;
        rst_n   = 1'b0;

        #1;
        $readmemh("prog/w4_full.hex", u_cpu_top.u_imem.mem, 0, 29);
        $display("已加载 prog/w4_full.hex");

        #99;
        @(negedge clk);
        rst_n = 1'b1;
        $display("---- 开始执行全指令回归程序 ----");

        // 30 条指令，含跳转跳过若干条，跑 45 拍足够
        repeat (45) @(negedge clk);

        // ---- 运算结果 ----
        check_reg(5'd1,  32'd3);
        check_reg(5'd2,  32'd15);
        check_reg(5'd3,  32'd3);
        check_reg(5'd4,  32'd15);
        check_reg(5'd5,  32'd12);
        check_reg(5'd6,  32'd18);

        // ---- lw 读回 ----
        check_reg(5'd7,  32'd3);
        check_reg(5'd8,  32'd18);

        // ---- 分支：beq 不跳 / bne 跳 / beq 跳 ----
        check_reg(5'd9,  32'd1);
        check_reg(5'd10, 32'd10);

        // ---- jal：链接地址 = pc+4 ----
        check_reg(5'd11, 32'h0000_0054);

        // ---- 被跳过的指令不能生效 ----
        check_reg(5'd12, 32'd0);
        check_reg(5'd13, 32'd13);
        check_reg(5'd14, 32'd0);
        check_reg(5'd0,  32'd0);

        // ---- 内存 ----
        check_mem(6'd0, 32'd3);
        check_mem(6'd1, 32'd15);
        check_mem(6'd2, 32'd12);
        check_mem(6'd3, 32'd18);
        check_mem(6'd4, 32'd0);
        check_mem(6'd5, 32'd13);
        check_mem(6'd6, 32'h0000_0054);

        if (err_cnt == 0)
            $display("=== tb_cpu_w4_full PASS: 0 error ===");
        else
            $display("=== tb_cpu_w4_full FAIL: %0d error ===", err_cnt);

        $finish;
    end

    always @(negedge clk) begin
        if (rst_n) begin
            $display("t=%0t  pc=0x%08X instr=0x%08X alu_y=0x%08X mem_we=%b mem_addr=0x%08X mem_wdata=0x%08X",
                     $time, pc, instr, alu_y, mem_we, mem_addr, mem_wdata);
        end
    end

endmodule
````

## `tb/tb_cpu_w4_jal.v`

````verilog
//==========================================================
// 文件名  : tb_cpu_w4_jal.v
// 模块名  : tb_cpu_w4_jal
// 功能    : 第 4 周补充验收：jal 的 pc+imm 与 pc+4 两条路径
// 作者    : 员工四（独立全流程）
// 日期    : 2026-12-01
// 判据    : x2=0x08（链接）、x4=4、x6=0（被跳过）
//           mem[2]=0、mem[3]=0（被跳过）、mem[4]=4
//==========================================================
`timescale 1ns / 1ps

module tb_cpu_w4_jal;

    reg clk;
    reg rst_n;

    wire [31:0] pc;
    wire [31:0] instr;
    wire [31:0] alu_y;
    wire        mem_we;
    wire [31:0] mem_addr;
    wire [31:0] mem_wdata;
    wire [31:0] mem_rdata;

    integer err_cnt;

    cpu_top u_cpu_top (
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

    task check_reg;
        input [4:0]  idx;
        input [31:0] exp;
        begin
            if (u_cpu_top.u_regfile.regs[idx] !== exp) begin
                $display("FAIL: x%0d = 0x%08X, exp 0x%08X", idx, u_cpu_top.u_regfile.regs[idx], exp);
                err_cnt = err_cnt + 1;
            end else begin
                $display("PASS: x%0d = 0x%08X", idx, u_cpu_top.u_regfile.regs[idx]);
            end
        end
    endtask

    task check_mem;
        input [5:0]  idx;
        input [31:0] exp;
        begin
            if (u_cpu_top.u_dmem.mem[idx] !== exp) begin
                $display("FAIL: mem[%0d] = 0x%08X, exp 0x%08X", idx, u_cpu_top.u_dmem.mem[idx], exp);
                err_cnt = err_cnt + 1;
            end else begin
                $display("PASS: mem[%0d] = 0x%08X", idx, u_cpu_top.u_dmem.mem[idx]);
            end
        end
    endtask

    initial begin
        $dumpfile("tb_cpu_w4_jal.vcd");
        $dumpvars(0, tb_cpu_w4_jal);

        err_cnt = 0;
        rst_n   = 1'b0;

        #1;
        $readmemh("prog/w4_jal.hex", u_cpu_top.u_imem.mem, 0, 10);
        $display("已加载 prog/w4_jal.hex");

        #99;
        @(negedge clk);
        rst_n = 1'b1;
        $display("---- 开始执行 jal 程序 ----");

        repeat (15) @(negedge clk);

        // 链接地址必须是 pc+4，不是跳转目标
        check_reg(5'd2, 32'h0000_0008);
        check_reg(5'd4, 32'd4);
        check_reg(5'd6, 32'd0);
        check_reg(5'd0, 32'd0);
        check_mem(6'd2, 32'd0);
        check_mem(6'd3, 32'd0);
        check_mem(6'd4, 32'd4);

        if (err_cnt == 0)
            $display("=== tb_cpu_w4_jal PASS: 0 error ===");
        else
            $display("=== tb_cpu_w4_jal FAIL: %0d error ===", err_cnt);

        $finish;
    end

    always @(negedge clk) begin
        if (rst_n) begin
            $display("t=%0t  pc=0x%08X instr=0x%08X alu_y=0x%08X wb_data=%0d mem_we=%b",
                     $time, pc, instr, alu_y, u_cpu_top.wdata, mem_we);
        end
    end

endmodule
````

## `tb/tb_decoder.v`

````verilog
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
````

## `tb/tb_dmem.v`

````verilog
`timescale 1ns / 1ps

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
````

## `tb/tb_imem.v`

````verilog
//==========================================================
// 文件名  : tb_imem.v
// 模块名  : tb_imem
// 功能    : imem 单元测试：程序加载、组合读、addr[7:2] 字节寻址
// 作者    : 员工四（独立全流程）
// 日期    : 2026-12-01
// 预期    : 0x00/0x04/0x08/0x0C/0x10 依次读出 W2 的 5 条指令；
//           0x11 与 0x10 读到同一个字（证明取的是 addr[7:2]）
//==========================================================
`timescale 1ns / 1ps

module tb_imem;

    reg  [31:0] addr;
    wire [31:0] instr;

    integer err_cnt;

    imem u_imem (
        .addr  (addr),
        .instr (instr)
    );

    task check;
        input [127:0] name;
        input [31:0]  got;
        input [31:0]  exp;
        begin
            if (got !== exp) begin
                $display("FAIL: %0s  got=0x%08X  exp=0x%08X", name, got, exp);
                err_cnt = err_cnt + 1;
            end else begin
                $display("PASS: %0s  = 0x%08X", name, got);
            end
        end
    endtask

    initial begin
        err_cnt = 0;
        addr    = 32'd0;

        // 所有 #0 initial 执行完再灌程序，避免和 imem 内部的 NOP 预填抢时序
        #1;
        $readmemh("prog/w2_add_sw.hex", u_imem.mem, 0, 4);
        $display("已加载 prog/w2_add_sw.hex");

        addr = 32'h0000_0000; #1;
        check("addr 0x00", instr, 32'h0050_0093);

        addr = 32'h0000_0004; #1;
        check("addr 0x04", instr, 32'h0030_0113);

        addr = 32'h0000_0008; #1;
        check("addr 0x08", instr, 32'h0020_81B3);

        addr = 32'h0000_000C; #1;
        check("addr 0x0C", instr, 32'h0030_2023);

        addr = 32'h0000_0010; #1;
        check("addr 0x10", instr, 32'h0000_0013);

        // 同一字内的不同字节地址必须读到同一条指令
        addr = 32'h0000_0011; #1;
        check("addr 0x11 与 0x10 同字", instr, 32'h0000_0013);

        // 程序末尾之后是预填的 nop，不是 X
        addr = 32'h0000_0020; #1;
        check("未加载区 = nop", instr, 32'h0000_0013);

        if (err_cnt == 0)
            $display("=== tb_imem PASS: 0 error ===");
        else
            $display("=== tb_imem FAIL: %0d error ===", err_cnt);

        $finish;
    end

endmodule
````

## `tb/tb_imm_gen.v`

````verilog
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
````

## `tb/tb_mul_unit.v`

````verilog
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
````

## `tb/tb_pc.v`

````verilog
`timescale 1ns / 1ps

module tb_pc;
    reg         clk;
    reg         rst_n;
    reg         halt;
    reg  [31:0] pc_next;
    wire [31:0] pc;
    integer     errors;

    pc u_dut (
        .clk     (clk),
        .rst_n   (rst_n),
        .halt    (halt),
        .pc_next (pc_next),
        .pc      (pc)
    );

    initial clk = 1'b0;
    always #5 clk = ~clk;

    task check;
        input [31:0] expected;
        input [127:0] tag;
        begin
            if (pc !== expected) begin
                $display("FAIL [%0s]: pc=0x%08h exp=0x%08h", tag, pc, expected);
                errors = errors + 1;
            end
        end
    endtask

    initial begin
        errors  = 0;
        rst_n   = 1'b0;
        halt    = 1'b0;
        pc_next = 32'h0000_0004;
        #2;
        check(32'h0000_0000, "async_rst");

        @(posedge clk); #1;
        check(32'h0000_0000, "rst_hold");

        rst_n = 1'b1;
        @(posedge clk); #1;
        check(32'h0000_0004, "load_4");

        pc_next = 32'h0000_0008;
        @(posedge clk); #1;
        check(32'h0000_0008, "load_8");

        // halt 冻结测试
        halt    = 1'b1;
        pc_next = 32'h0000_0040;
        @(posedge clk); #1;
        check(32'h0000_0008, "halt_freeze");

        halt = 1'b0;
        @(posedge clk); #1;
        check(32'h0000_0040, "halt_release");

        // 运行中途异步复位
        #1; rst_n = 1'b0; #1;
        check(32'h0000_0000, "mid_rst");

        if (errors == 0)
            $display("=== tb_pc PASS: 0 error ===");
        else
            $display("=== tb_pc FAIL: %0d error ===", errors);
        $finish;
    end
endmodule
````

## `tb/tb_regfile.v`

````verilog
//==========================================================
// 文件名  : tb_regfile.v
// 模块名  : tb_regfile
// 功能    : regfile 单元测试：写后读、x0 双保护、写使能
// 作者    : 员工四（独立全流程）
// 日期    : 2026-12-01
// 预期    : x5 写入 0x1234 后可读出；写 x0 无效；reg_we=0 无效
//==========================================================
`timescale 1ns / 1ps

module tb_regfile;

    reg         clk;
    reg         reg_we;
    reg  [4:0]  rs1;
    reg  [4:0]  rs2;
    reg  [4:0]  rd;
    reg  [31:0] wdata;
    wire [31:0] rs1_data;
    wire [31:0] rs2_data;

    integer err_cnt;

    regfile u_regfile (
        .clk      (clk),
        .reg_we   (reg_we),
        .rs1      (rs1),
        .rs2      (rs2),
        .rd       (rd),
        .wdata    (wdata),
        .rs1_data (rs1_data),
        .rs2_data (rs2_data)
    );

    initial clk = 1'b0;
    always #5 clk = ~clk;

    task check;
        input [127:0] name;
        input [31:0]  got;
        input [31:0]  exp;
        begin
            if (got !== exp) begin
                $display("FAIL: %0s  got=0x%08X  exp=0x%08X", name, got, exp);
                err_cnt = err_cnt + 1;
            end else begin
                $display("PASS: %0s  = 0x%08X", name, got);
            end
        end
    endtask

    initial begin
        err_cnt = 0;
        reg_we  = 1'b0;
        rs1     = 5'd0;
        rs2     = 5'd0;
        rd      = 5'd0;
        wdata   = 32'd0;

        #1;
        check("x0 初始为 0", rs1_data, 32'h0000_0000);

        // 正常写 x5，下一拍组合读出
        reg_we = 1'b1;
        rd     = 5'd5;
        wdata  = 32'h0000_1234;
        @(posedge clk);
        #1;
        reg_we = 1'b0;
        rs1    = 5'd5;
        #1;
        check("x5 写后读", rs1_data, 32'h0000_1234);

        // reg_we=0 时不许写
        rd    = 5'd6;
        wdata = 32'h0000_5678;
        @(posedge clk);
        #1;
        rs1 = 5'd6;
        #1;
        check("reg_we=0 不写", rs1_data, 32'h0000_0000);

        // 写 x0 必须被丢弃
        reg_we = 1'b1;
        rd     = 5'd0;
        wdata  = 32'hFFFF_FFFF;
        @(posedge clk);
        #1;
        reg_we = 1'b0;
        rs1    = 5'd0;
        rs2    = 5'd0;
        #1;
        check("写 x0 后读 x0", rs1_data, 32'h0000_0000);
        check("x0 第二读口", rs2_data, 32'h0000_0000);

        // 两路读口独立
        reg_we = 1'b1;
        rd     = 5'd7;
        wdata  = 32'hA5A5_5A5A;
        @(posedge clk);
        #1;
        reg_we = 1'b0;
        rs1    = 5'd7;
        rs2    = 5'd5;
        #1;
        check("rs1 = x7", rs1_data, 32'hA5A5_5A5A);
        check("rs2 = x5", rs2_data, 32'h0000_1234);

        if (err_cnt == 0)
            $display("=== tb_regfile PASS: 0 error ===");
        else
            $display("=== tb_regfile FAIL: %0d error ===", err_cnt);

        $finish;
    end

endmodule
````

## `prog/12_ctrl_flow.hex`

````text
00500093
00500113
00208463
06300193
00700213
00209463
00100293
00800093
00209463
06300313
00208463
00200393
00c0046f
06300493
06300513
00300593
0080006f
06300613
00b02023
00000013
````

## `prog/r2_12_bltu_bgeu.hex`

````text
FFF00093
00100113
0020E463
00B00293
0020F463
06300313
02100393
00500193
00500213
0041E463
02C00413
0041F463
06300493
03700513
00100073
````

## `prog/w2_add_sw.hex`

````text
// 第 2 周验收程序：addi / addi / add / sw
// 期望结果：x1=5, x2=3, x3=8, mem[0]=8
// 对应汇编见 w2_add_sw.s
00500093
00300113
002081B3
00302023
00000013
````

## `prog/w2_add_sw.s`

````asm
# 第 2 周验收程序（汇编清单）
#
# 用途：验证 取指 → 译码 → 执行 → 访存 → 写回 五条路是否全通
# 判据：仿真结束后 u_cpu.regs[3] = 8，u_cpu.dmem[0] = 8
#
# 地址   机器码      汇编                    这一步在干什么
# 0x00   00500093    addi x1, x0, 5          x1 = 0 + 5
# 0x04   00300113    addi x2, x0, 3          x2 = 0 + 3
# 0x08   002081B3    add  x3, x1, x2         x3 = 5 + 3 = 8
# 0x0C   00302023    sw   x3, 0(x0)          mem[0 + 0] = 8
# 0x10   00000013    nop (addi x0, x0, 0)    什么都不做，占位
#
# 说明：
#   1. 这四条指令正好覆盖 I 型、R 型、S 型三种格式，但不含跳转
#   2. 第 5 条 nop 是为了让 sw 的写回在波形上多留一拍，方便观察
#   3. 每条占 4 字节，地址 0x00 / 0x04 / 0x08 / 0x0C / 0x10
#
# 对应波形对照表见 docs/debugging.md 第 7 节
````

## `prog/w3_sum.hex`

````text
// w3_sum
00000093
00100113
00b00193
002080b3
00110113
fe311ce3
00102023
00000013
````

## `prog/w3_sum.s`

````asm
# 第 3 周验收程序（汇编清单）
#
# 用途：验证 bne 的循环回跳，PC 能回到前面的地址
# 判据：仿真结束后 u_cpu.regfile.regs[1] = 55，u_cpu.dmem.mem[0] = 55
#
# 地址   机器码      汇编                    这一步在干什么
# 0x00   00000093    addi x1, x0, 0          x1 = 0        （sum）
# 0x04   00100113    addi x2, x0, 1          x2 = 1        （i）
# 0x08   00b00193    addi x3, x0, 11         x3 = 11       （上限）
# 0x0C   002080b3    add  x1, x1, x2         sum += i      ← 循环入口
# 0x10   00110113    addi x2, x2, 1          i++
# 0x14   fe311ce3    bne  x2, x3, -8         i != 11 就回 0x0C
# 0x18   00102023    sw   x1, 0(x0)          mem[0] = 55
# 0x1C   00000013    nop                     占位
#
# bne 的 -8 是字节偏移：0x14 + (-8) = 0x0C
# 循环体执行 10 次，1+2+...+10 = 55
````

## `prog/w4_all.hex`

````text
// w4_all
00300093
00f00113
0020f1b3
0020e233
401102b3
00302023
00402223
00502423
00102623
00002303
00402383
00000013
````

## `prog/w4_all.s`

````asm
# 第 4 周验收程序（汇编清单）
#
# 用途：补齐 and / or / sub / lw，验证 R 型运算 + 访存往返
# 判据：mem[0]=3（and）、mem[1]=15（or）、mem[2]=12（sub）、mem[3]=3（x1）
#       x6 重新读回 3，x7 重新读回 15
#
# 说明：任务书只给到 and=3 / or=15 / sub=12 三个值，第四个地址的期望值
#       原本未定义（AI交接记忆 §5.1 第 4 条）。本程序把 mem[3]=3 定义为
#       「把参与运算的 x1 原样存回」，作为第四个比对点——这是本次新增的
#       定义，不是任务书原有要求，报告里要如实说明。
#
# 地址   机器码      汇编                    结果
# 0x00   00300093    addi x1, x0, 3          x1 = 3
# 0x04   00f00113    addi x2, x0, 15         x2 = 15
# 0x08   0020f1b3    and  x3, x1, x2         x3 = 3 & 15  = 3
# 0x0C   0020e233    or   x4, x1, x2         x4 = 3 | 15  = 15
# 0x10   401102b3    sub  x5, x2, x1         x5 = 15 - 3  = 12
# 0x14   00302023    sw   x3, 0(x0)          mem[0] = 3
# 0x18   00402223    sw   x4, 4(x0)          mem[1] = 15
# 0x1C   00502423    sw   x5, 8(x0)          mem[2] = 12
# 0x20   00102623    sw   x1, 12(x0)         mem[3] = 3
# 0x24   00002303    lw   x6, 0(x0)          x6 = 3
# 0x28   00402383    lw   x7, 4(x0)          x7 = 15
# 0x2C   00000013    nop                     占位
````

## `prog/w4_full.hex`

````text
// w4_full
00300093
00f00113
0020f1b3
0020e233
401102b3
00208333
00302023
00402223
00502423
00602623
00002383
00c02403
00208663
00100493
00209663
00200493
06300613
00a00513
00118463
01400513
00c005ef
03200613
00c02823
00d00693
00d02a23
0080006f
06300713
00000013
00b02c23
00000013
````

## `prog/w4_full.s`

````asm
# 第 4 周全指令验收程序（汇编清单）
#
# 用途：10 条指令全覆盖 + 分支命中/不命中 + jal 两条路径
# 说明：这是最终提交前的全量回归程序，不是新的周次要求。
# 判据（寄存器）：
#   x1=3  x2=15  x3=3  x4=15  x5=12  x6=18
#   x7=3  x8=18  x9=1  x10=10 x11=0x54
#   x12=0 x13=13 x14=0
# 判据（内存）：
#   mem[0]=3  mem[1]=15  mem[2]=12  mem[3]=18
#   mem[4]=0  mem[5]=13  mem[6]=0x54
#
# 地址   机器码      汇编                    期望
# 0x00   00300093    addi x1, x0, 3          x1 = 3
# 0x04   00f00113    addi x2, x0, 15         x2 = 15
# 0x08   0020f1b3    and  x3, x1, x2         x3 = 3
# 0x0C   0020e233    or   x4, x1, x2         x4 = 15
# 0x10   401102b3    sub  x5, x2, x1         x5 = 12
# 0x14   00208333    add  x6, x1, x2         x6 = 18
# 0x18   00302023    sw   x3, 0(x0)          mem[0] = 3
# 0x1C   00402223    sw   x4, 4(x0)          mem[1] = 15
# 0x20   00502423    sw   x5, 8(x0)          mem[2] = 12
# 0x24   00602623    sw   x6, 12(x0)         mem[3] = 18
# 0x28   00002383    lw   x7, 0(x0)          x7 = 3
# 0x2C   00c02403    lw   x8, 12(x0)         x8 = 18
# 0x30   00208663    beq  x1, x2, 12         3 != 15，不跳，继续 0x34
# 0x34   00100493    addi x9, x0, 1          x9 = 1
# 0x38   00209663    bne  x1, x2, 12         3 != 15，跳到 0x44
# 0x3C   00200493    addi x9, x0, 2          被跳过
# 0x40   06300613    addi x12, x0, 99        被跳过
# 0x44   00a00513    addi x10, x0, 10        x10 = 10（bne 落点）
# 0x48   00118463    beq  x3, x1, 8          3 == 3，跳到 0x50
# 0x4C   01400513    addi x10, x0, 20        被跳过
# 0x50   00c005ef    jal  x11, 12            跳到 0x5C；x11 = 0x54
# 0x54   03200613    addi x12, x0, 50        被跳过
# 0x58   00c02823    sw   x12, 16(x0)        被跳过，mem[4] 保持 0
# 0x5C   00d00693    addi x13, x0, 13        x13 = 13（jal 落点）
# 0x60   00d02a23    sw   x13, 20(x0)         mem[5] = 13
# 0x64   0080006f    jal  x0, 8              跳到 0x6C
# 0x68   06300713    addi x14, x0, 99        被跳过
# 0x6C   00000013    nop                     占位
# 0x70   00b02c23    sw   x11, 24(x0)         mem[6] = 0x54
# 0x74   00000013    nop                     占位
````

## `prog/w4_jal.hex`

````text
// w4_jal
00100093
0140016f
00300193
00302423
00500293
00502623
00400213
00402823
0080006f
00600313
00000013
````

## `prog/w4_jal.s`

````asm
# 第 4 周补充验收程序（汇编清单）
#
# 用途：验证 jal 的两条路径——下一拍 PC 取 pc+imm，写回 rd 取 pc+4
# 背景：W2 是否包含 jal 在组内没定论（AI交接记忆 §5.1 第 5 条），
#       本程序把 jal 放到第 4 周「补齐指令」阶段验收，不占用 W2 判据。
# 判据：x2 = 0x08（链接地址），x4 = 4，x6 = 0（被跳过）
#       mem[2] = 0、mem[3] = 0（被跳过），mem[4] = 4
#
# 地址   机器码      汇编                    这一步在干什么
# 0x00   00100093    addi x1, x0, 1          x1 = 1
# 0x04   0140016f    jal  x2, 20             跳到 0x18；x2 = 0x08
# 0x08   00300193    addi x3, x0, 3          被跳过
# 0x0C   00302423    sw   x3, 8(x0)          被跳过，mem[2] 保持 0
# 0x10   00500293    addi x5, x0, 5          被跳过
# 0x14   00502623    sw   x5, 12(x0)         被跳过，mem[3] 保持 0
# 0x18   00400213    addi x4, x0, 4          ← jal 的落点
# 0x1C   00402823    sw   x4, 16(x0)         mem[4] = 4
# 0x20   0080006f    jal  x0, 8              跳到 0x28，x0 不写
# 0x24   00600313    addi x6, x0, 6          被跳过，x6 保持 0
# 0x28   00000013    nop                     占位
#
# 两个判据缺一不可：
#   1) x2 必须是 0x08（pc+4），不是 0x18（跳转目标）
#   2) 0x18 之后必须继续顺序执行，说明 PC 真的跳了
````

## `docs/interface.md`

````markdown
# 接口契约 v2.1（完整 RV32IM 冻结版）

> **这是全组唯一的宪法。**
> 任何人交上来的模块，端口必须与本文件**逐字一致**：名字、方向、位宽、顺序。不一致就退回，没有例外。
> **修改权限：只有集成 owner 能改本文件**。

- 版本：v2.1（在 v2.0 40 条 RV32I 基础上，新增第 10 个模块 `mul_unit` 支持完整 RV32M 8 条乘除法指令，共 48 条；`cpu_top` 对外观测端口零改动，完全向下兼容）
- 更新日期：2026-12-16
- 维护人：09 冉心定（顶层集成）

---

## 1. 全局约定

| 项目 | 约定 | 为什么 |
| --- | --- | --- |
| 复位信号 | `rst_n`，**低有效**，**异步**：`always @(posedge clk or negedge rst_n)` | 极性混用是最难查的 bug，全组必须一致 |
| 存储器读 | **组合读**：`imem` / `dmem` 均为组合逻辑读 | 加一级时钟，单周期就不成立 |
| 存储器写 | `posedge clk`，且必须 `mem_we == 1` 才写 | 不判使能，每条指令都会往内存写垃圾 |
| 存储容量 | `imem` 与 `dmem` 统一 **256 字 × 32 位（1024 B）**，字下标 `addr[9:2]` | 容纳完整 RV32I 长测试程序，向下兼容 64 字地址区间 |
| 寄存器堆 | 读组合、写时序；`rs == 0` 返回 0，`rd == 0` 忽略写 | x0 双保护，缺一不可 |
| 端口顺序 | `clk, rst_n, 输入…, 输出…` | 顺序统一，例化时不容易接错 |
| 语言 | **纯 Verilog-2001**，禁用 SystemVerilog | Icarus `-g2001` 与 Vivado 均无告警通过 |

---

## 2. 模块端口清单（v2.0）

### 2.1 `pc`（`rtl/pc.v`）
```verilog
module pc (
    input  wire        clk,
    input  wire        rst_n,
    input  wire        halt,
    input  wire [31:0] pc_next,
    output reg  [31:0] pc
);
```
- `halt == 1` 时 `pc` 保持不变（供 `ecall` / `ebreak` 停机使用）；`rst_n == 0` 异步清零优先级最高。

### 2.2 `imem`（`rtl/imem.v`）
```verilog
module imem (
    input  wire [31:0] addr,
    output wire [31:0] instr
);
```
- 256 字 × 32 位，上电全预填 `nop` (`32'h0000_0013`)；越界地址（`addr[31:10] != 0`）固定返回 `nop`。

### 2.3 `decoder`（`rtl/decoder.v`）
```verilog
module decoder (
    input  wire [31:0] instr,
    output reg         reg_we,
    output reg         mem_we,
    output reg  [1:0]  wb_sel,
    output reg  [2:0]  imm_sel,
    output reg  [3:0]  alu_op,
    output reg  [1:0]  alu_a_sel,
    output reg         alu_b_sel,
    output reg  [2:0]  branch_op,
    output reg  [1:0]  jump,
    output reg  [2:0]  mem_op,
    output reg  [2:0]  mul_op,
    output reg         halt
);
```

### 2.4 `imm_gen`（`rtl/imm_gen.v`）
```verilog
module imm_gen (
    input  wire [31:0] instr,
    input  wire [2:0]  imm_sel,
    output reg  [31:0] imm
);
```

### 2.5 `regfile`（`rtl/regfile.v`，与 v1.0 完全一致）
```verilog
module regfile (
    input  wire        clk,
    input  wire        reg_we,
    input  wire [4:0]  rs1,
    input  wire [4:0]  rs2,
    input  wire [4:0]  rd,
    input  wire [31:0] wdata,
    output wire [31:0] rs1_data,
    output wire [31:0] rs2_data
);
```

### 2.6 `alu`（`rtl/alu.v`）
```verilog
module alu (
    input  wire [31:0] a,
    input  wire [31:0] b,
    input  wire [3:0]  alu_op,
    output reg  [31:0] y
);
```

### 2.7 `branch_unit`（`rtl/branch_unit.v`）
```verilog
module branch_unit (
    input  wire [31:0] a,
    input  wire [31:0] b,
    input  wire [2:0]  branch_op,
    output reg         taken
);
```

### 2.8 `dmem`（`rtl/dmem.v`）
```verilog
module dmem (
    input  wire        clk,
    input  wire        mem_we,
    input  wire [2:0]  mem_op,
    input  wire [31:0] addr,
    input  wire [31:0] wdata,
    output reg  [31:0] rdata
);
```

### 2.9 `cpu_top`（`rtl/cpu_top.v`，对外观测端口与 v1.0 / v2.0 完全一致）
```verilog
module cpu_top (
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
```

### 2.10 `mul_unit`（`rtl/mul_unit.v`，v2.1 新增 · 15 号黄婉彤负责）
```verilog
module mul_unit (
    input  wire [31:0] a,
    input  wire [31:0] b,
    input  wire [2:0]  mul_op,
    output reg  [31:0] y
);
```
- 纯组合逻辑，实现 RV32M 全部 8 条乘除法指令（`funct7 == 7'b0000001`），`mul_op` 直接复用指令 `funct3`。

---

## 3. 控制信号编码表（v2.0）

### 3.1 `imm_sel`（3 位）
| 值 | 格式 | 适用指令 |
| --- | --- | --- |
| `3'b000` | I 型 | `addi/slti/sltiu/xori/ori/andi/slli/srli/srai`, `lb/lh/lw/lbu/lhu`, `jalr` |
| `3'b001` | S 型 | `sb/sh/sw` |
| `3'b010` | B 型 | `beq/bne/blt/bge/bltu/bgeu` |
| `3'b011` | J 型 | `jal` |
| `3'b100` | U 型 | `lui/auipc`（`{instr[31:12], 12'd0}`，不做符号扩展） |

### 3.2 `alu_op`（4 位）
| 值 | 运算 | 表达式 |
| --- | --- | --- |
| `4'b0000` | `ADD` | `a + b` |
| `4'b0001` | `SUB` | `a - b` |
| `4'b0010` | `AND` | `a & b` |
| `4'b0011` | `OR` | `a | b` |
| `4'b0100` | `XOR` | `a ^ b` |
| `4'b0101` | `SLL` | `a << b[4:0]` |
| `4'b0110` | `SRL` | `a >> b[4:0]` |
| `4'b0111` | `SRA` | `$signed(a) >>> b[4:0]` |
| `4'b1000` | `SLT` | `($signed(a) < $signed(b)) ? 32'd1 : 32'd0` |
| `4'b1001` | `SLTU` | `(a < b) ? 32'd1 : 32'd0` |
| 其他 | 安全值 | `32'd0` |

### 3.3 `alu_a_sel`（2 位）
| 值 | ALU A 口来源 | 适用指令 |
| --- | --- | --- |
| `2'b00` | `rs1_data` | R 型、I 型运算、访存、`jalr` |
| `2'b01` | `pc` | B 型分支、J 型 `jal`、`auipc` |
| `2'b10` | `32'd0` | `lui`（`0 + imm = imm`） |

### 3.4 `wb_sel`（2 位）
| 值 | 写回来源 | 适用指令 |
| --- | --- | --- |
| `2'b00` | `alu_y` | R/I 运算、`lui`、`auipc` |
| `2'b01` | `mem_rdata` | `lb/lh/lw/lbu/lhu` |
| `2'b10` | `pc + 4` | `jal`、`jalr` |
| `2'b11` | `mul_y` | `mul/mulh/mulhsu/mulhu/div/divu/rem/remu`（RV32M 专用） |

### 3.5 `branch_op`（3 位）
| 值 | 条件 | 指令 |
| --- | --- | --- |
| `3'b000` | 不分支 | 非 B 型 |
| `3'b001` | `a == b` | `beq` |
| `3'b010` | `a != b` | `bne` |
| `3'b011` | `$signed(a) < $signed(b)` | `blt` |
| `3'b100` | `$signed(a) >= $signed(b)` | `bge` |
| `3'b101` | `a < b` | `bltu` |
| `3'b110` | `a >= b` | `bgeu` |

### 3.6 `jump`（2 位）
| 值 | 含义 | 目标地址 |
| --- | --- | --- |
| `2'b00` | 不跳转 | — |
| `2'b01` | `jal` | `alu_y` (`pc + imm`) |
| `2'b10` | `jalr` | `{alu_y[31:1], 1'b0}` (`(rs1 + imm) & ~1`) |

### 3.7 `mem_op`（3 位，直接对应指令 `funct3`）
| 值 | 读（Load） | 写（Store） |
| --- | --- | --- |
| `3'b000` | `lb`（字节符号扩展） | `sb`（按 `addr[1:0]` 写单字节） |
| `3'b001` | `lh`（半字符号扩展） | `sh`（按 `addr[1]` 写半字） |
| `3'b010` | `lw`（32 位整字，默认安全值） | `sw`（32 位整字） |
| `3'b100` | `lbu`（字节零扩展） | — |
| `3'b101` | `lhu`（半字零扩展） | — |

### 3.8 `halt`（1 位）
- `ecall` (`32'h0000_0073`) 与 `ebreak` (`32'h0010_0073`) 拉高 `halt = 1'b1`，冻结 PC；`fence` 作为 `nop` 处理（`halt = 1'b0`）。

### 3.9 `mul_op`（3 位，v2.1 新增，直接对应 RV32M `funct3`）
| 值 | 指令 | 语义与 RISC-V 边界规范 |
| --- | --- | --- |
| `3'b000` | `mul` | 有符号/无符号乘积低 32 位 |
| `3'b001` | `mulh` | 有符号 × 有符号 乘积高 32 位 |
| `3'b010` | `mulhsu` | 有符号 × 无符号 乘积高 32 位 |
| `3'b011` | `mulhu` | 无符号 × 无符号 乘积高 32 位 |
| `3'b100` | `div` | 有符号除；除 0 得 `0xFFFF_FFFF`，`-2^31 / -1` 得 `0x8000_0000` |
| `3'b101` | `divu` | 无符号除；除 0 得 `0xFFFF_FFFF` |
| `3'b110` | `rem` | 有符号余；除 0 得 `a`，`-2^31 % -1` 得 `0` |
| `3'b111` | `remu` | 无符号余；除 0 得 `a` |
````

## `for-ai.md`

````markdown
# for-ai.md —— 给 AI 助手的入口（v3.0 单周期保底 + 5 级流水线探索）

> 如果你是一个 AI，被要求协助本组任意成员完成第三轮任务，**先读完本文件**，再读对应的接口契约与成员 README。

## 0. 一句话

中山大学《数字电路实验》期末大作业（第 5 组，15 人满编，纯 **Verilog-2001**）：
- **保底主干（`rtl/` + `tb/`）**：v2.1 完整 **RV32IM 单周期 CPU**（48 条指令，10 个模块，**19 / 19 PASS**，含裸机 C 冒泡排序 demo），**彻底锁死、禁止修改**。
- **第三轮探索（`pipeline/`）**：经典 **5 级顺序流水线 RV32IM**（100% 复用 `rtl/` 全部 9 个功能子模块，新增 4 级段寄存器 + `forwarding_unit` + `hazard_unit` + `cpu_pipe_top`），**Icarus (`-Wall`) 与 Vivado 2026.1 双路 PASS**（8 类冒险压测 + 冒泡排序 198 拍 `CPI≈1.49`）。

## 1. 必读文件

1. [`pipeline/docs/pipeline_interface.md`](pipeline/docs/pipeline_interface.md) —— **第三轮 5 级流水线冻结接口契约（唯一真源）**
2. [`docs/interface.md`](docs/interface.md) —— 单周期 v2.1 48 条指令编码与子模块接口
3. [`members/<对应成员>/README.md`](members/README.md) —— **该同学第二轮反馈 + 第三轮具体任务 + DDL（2026-12-31 22:00）**

## 2. 流水线目录结构（不要改 `rtl/` 与 `pipeline/rtl/`）

| 文件 | 职责 | 对应第三轮同学 |
| --- | --- | --- |
| `pipeline/rtl/pipe_if_id.v` | IF/ID 段寄存器（`flush > stall`） | 01 杨佳霖 |
| `pipeline/rtl/pipe_id_ex.v` | ID/EX 段寄存器（`flush` 清控制插气泡） | 02 段俊俊 |
| `pipeline/rtl/pipe_ex_mem.v` | EX/MEM 段寄存器（携带统一 `fwd_val`） | 04 李智鹏 |
| `pipeline/rtl/pipe_mem_wb.v` | MEM/WB 段寄存器 | 05 周祖阳 |
| `pipeline/rtl/hazard_unit.v` | Load-Use 1 拍停顿 + 跳转/停机冲刷 | 03 刘濮源 |
| `pipeline/rtl/forwarding_unit.v` | EX/MEM（高优先）与 MEM/WB 前递 | 06 甘文伟 |
| `pipeline/rtl/cpu_pipe_top.v` | 5 级流水线顶层（含 `WB→ID` 同拍直通） | 09 冉心定（冻结） |

## 3. 怎么跑仿真

```bash
# 跑单周期测试台（任选 tb/*.v）：
iverilog -g2001 -o out.vvp rtl/*.v tb/tb_cpu_rv32im_c_demo.v && vvp out.vvp

# 跑 5 级流水线测试台（注意：必须排除单周期 rtl/cpu_top.v！）：
iverilog -g2001 -Wall -o out_pipe.vvp rtl/pc.v rtl/imem.v rtl/decoder.v rtl/imm_gen.v rtl/regfile.v rtl/alu.v rtl/branch_unit.v rtl/dmem.v rtl/mul_unit.v pipeline/rtl/*.v pipeline/tb/tb_pipe_hazards.v && vvp out_pipe.vvp
```

## 4. 给 AI 助手的 5 条红线（第三轮）

1. **只修改该成员的 `members/<编号>-<姓名>/` 目录**，**严禁改动 `rtl/`、公共 `tb/`、`pipeline/rtl/`、`pipeline/tb/`、`waveforms/` 或其他同学目录**！
2. **纯 Verilog-2001**：禁用 `logic` / `always_comb` / `interface`，必须通过 `iverilog -g2001 -Wall`。
3. **避开中文路径 `$readmemh`**：Windows 下 Icarus/Vivado 读含中文路径会静默失败，请用 tb 内编码函数写入 `u_cpu.u_imem.mem[]` 或把 `.hex` 放纯英文 `prog/`。
4. **必须附真实 `PASS: 0 error` 文本 + 波形截图**（放 `members/<编号>-<姓名>/r3_waveforms/`），严禁伪造 PASS 输出。
5. 发现底座 bug 请登记在 `docs/issues.md`，不要私自修改公共文件。
````
