//==========================================================
// 文件名  : cpu_top.v
// 模块名  : cpu_top
// 功能    : 单周期 RISC-V CPU 顶层接线（**不是空壳**，是本阶段唯一真逻辑）
// 作者    : 集成（全组只有集成能改本文件）
// 日期    : 2026-12-01
// 接口版本: v1.0（docs/interface.md §2.9）
// 说明    : 本文件只做三件事：例化 8 个模块、连内部线、算两个二选一。
//           端口逐字照契约，不许增删。
//
//----------------------------------------------------------
// 一、模块层次（9 个模块 = 1 个顶层 + 8 个子模块）
//
//   cpu_top
//   ├── u_pc         程序计数器（唯一必须复位的寄存器）
//   ├── u_imem       指令存储器（组合读）
//   ├── u_decoder    主译码器（组合，出 8 个控制信号）
//   ├── u_imm_gen    立即数生成（I / S / B / J）
//   ├── u_regfile    32×32 寄存器堆（2 读 1 写）
//   ├── u_alu        算术逻辑单元（加/减/与/或）
//   ├── u_branch_unit 分支条件比较（beq / bne）
//   └── u_dmem       数据存储器（组合读、上升沿写）
//
//----------------------------------------------------------
// 二、一条指令在数据通路上的流向（自上而下读）
//
//   pc ──► imem ──► instr ──┬──► decoder ──► 8 个控制信号（喂给下面每一级）
//                           └──► imm_gen ──► imm
//
//   instr[19:15] rs1 ──► regfile ──► rs1_data ──► [alu_a 二选一] ─┐
//   instr[24:20] rs2 ──► regfile ──► rs2_data ──► [alu_b 二选一] ─┤
//   pc ──────────────────────────────────────────────────────────┤
//   imm ─────────────────────────────────────────────────────────┘
//                                                        │
//                                                        ▼
//                                                       ALU ──► alu_y
//                                                        │
//                        ┌───────────────────────────────┼──────────────┐
//                        ▼                               ▼              ▼
//                    mem_addr（地址）              [wb 三选一] ◄── mem_rdata
//                        │                               │
//                        ▼                               ▼
//                      dmem ──► mem_rdata           regfile 写口
//                                                        ▲
//                                                  pc_plus4（jal 专用）
//                                                        ▲
//   pc ──► pc_plus4 ───────────────────────────────────────┘
//
//   pc_sel = jump | branch_taken  ──► pc_next = pc_sel ? (pc+imm) : (pc+4)
//
//----------------------------------------------------------
// 三、全文件只有 3 处「二选一 / 三选一」，都要能讲清为什么
//
//   ① alu_a（A 口）：平时接 rs1；分支/跳转时接 pc
//      因为 beq/bne/jal 要算的是 pc+imm 这个「地址」，不是 rs1+rs2 这个「运算」。
//      复用同一个加法器，省掉一个专用地址加法器，代价是多一个 32 位二选一。
//
//   ② alu_b（B 口）：0 接 rs2，1 接立即数
//      R 型两个操作数都在寄存器里；addi/lw/sw/分支 的第二个操作数在指令里。
//
//   ③ wdata（写回）：00 取 ALU 结果 / 01 取内存读出 / 10 取 PC+4
//      lw 要写回「从内存读到的数」，jal 要写回「返回地址 PC+4」，
//      这两条路都不在 ALU 的输出上，所以必须有第三个选择。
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

    // ---------------- 内部连线 ----------------
    wire [31:0] pc_i;
    wire [31:0] instr_i;
    wire [31:0] alu_y_i;
    wire        mem_we_i;
    wire [31:0] mem_rdata_i;

    wire [31:0] pc_next;
    wire [31:0] pc_plus4;
    wire [31:0] rs1_data;
    wire [31:0] rs2_data;
    wire [31:0] imm;
    wire [31:0] alu_a;
    wire [31:0] alu_b;
    wire [31:0] wdata;

    wire        reg_we;
    wire        alu_b_sel;
    wire        jump;
    wire        branch_taken;
    wire        pc_sel;
    wire [1:0]  wb_sel;
    wire [1:0]  imm_sel;
    wire [2:0]  alu_op;
    wire [1:0]  branch_op;

    // ---------------- 1. 取指 ----------------
    pc u_pc (
        .clk     (clk),
        .rst_n   (rst_n),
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
        .alu_b_sel (alu_b_sel),
        .branch_op (branch_op),
        .jump      (jump)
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
    // 二选一之一：A 口平时接 rs1；分支/跳转时接 pc，用来算目标地址 pc+imm
    assign alu_a = (jump || (branch_op != 2'b00)) ? pc_i : rs1_data;
    // B 口：0 接 rs2，1 接立即数（sw 的地址、分支目标都靠这一路）
    assign alu_b = alu_b_sel ? imm : rs2_data;

    alu u_alu (
        .a      (alu_a),
        .b      (alu_b),
        .alu_op (alu_op),
        .y      (alu_y_i)
    );

    branch_unit u_branch_unit (
        .a         (rs1_data),
        .b         (rs2_data),
        .branch_op (branch_op),
        .taken     (branch_taken)
    );

    // ---------------- 5. 访存 ----------------
    assign mem_addr  = alu_y_i;     // 地址由 ALU 算：rs1 + imm
    assign mem_wdata = rs2_data;    // 要存的数永远是 rs2

    dmem u_dmem (
        .clk     (clk),
        .mem_we  (mem_we_i),
        .addr    (mem_addr),
        .wdata   (mem_wdata),
        .rdata   (mem_rdata_i)
    );

    // ---------------- 6. 写回 ----------------
    // 三选一：00 = ALU 结果 / 01 = 内存读出 / 10 = PC+4（jal 专用）
    assign wdata = (wb_sel == 2'b01) ? mem_rdata_i :
                   (wb_sel == 2'b10) ? pc_plus4   : alu_y_i;

    // ---------------- 7. 下一条 PC ----------------
    assign pc_plus4 = pc_i + 32'd4;
    assign pc_sel   = jump | branch_taken;          // 不在 decoder 里，顶层算
    assign pc_next  = pc_sel ? alu_y_i : pc_plus4;

    // ---------------- 8. 观测端口 ----------------
    assign pc        = pc_i;
    assign instr     = instr_i;
    assign alu_y     = alu_y_i;
    assign mem_we    = mem_we_i;
    assign mem_rdata = mem_rdata_i;

endmodule
