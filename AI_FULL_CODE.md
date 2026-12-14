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
- `rtl/pc.v`
- `rtl/regfile.v`
- `tb/tb_alu.v`
- `tb/tb_branch_unit.v`
- `tb/tb_cpu_top.v`
- `tb/tb_cpu_w3_sum.v`
- `tb/tb_cpu_w4_all.v`
- `tb/tb_cpu_w4_full.v`
- `tb/tb_cpu_w4_jal.v`
- `tb/tb_decoder.v`
- `tb/tb_dmem.v`
- `tb/tb_imem.v`
- `tb/tb_imm_gen.v`
- `tb/tb_pc.v`
- `tb/tb_regfile.v`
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
// 功能    : 32 位算术逻辑单元，实现加 / 减 / 与 / 或
// 作者    : 员工四（独立全流程）
// 日期    : 2026-12-01
// 接口版本: v1.0（docs/interface.md §2.6）
// 说明    : alu_op 编码见 interface.md §3.2：000 加 / 001 减 / 010 与 / 011 或。
//           分支/跳转目标、sw/lw 的地址也走加法这一路，000 不能改。
//
//----------------------------------------------------------
// alu_op 与指令的对应关系（十条指令只用到 4 种运算）
//
//   alu_op 运算   谁在用
//   000    加     add；addi；lw/sw 的地址（rs1+imm）；
//                 beq/bne/jal 的目标地址（pc+imm）
//   001    减     sub（靠 funct7=0100000 区分，不靠 funct3）
//   010    与     and（funct3=111）
//   011    或     or （funct3=110）
//
// 两条容易问倒的点：
//   ① add 和 sub 的 funct3 都是 000，只能靠 funct7 区分——见 decoder.v。
//   ② 加法这一路被 5 类指令共用，是全设计复用度最高的电路；
//      它同时也是 lw 的关键路径起点（地址→dmem→写回）。
//==========================================================
`timescale 1ns / 1ps

module alu (
    input  wire [31:0] a,
    input  wire [31:0] b,
    input  wire [2:0]  alu_op,
    output reg  [31:0] y
);

    always @(*) begin
        case (alu_op)
            3'b000: y = a + b;
            3'b001: y = a - b;
            3'b010: y = a & b;
            3'b011: y = a | b;
            default: y = 32'd0;
        endcase
    end

endmodule
````

## `rtl/branch_unit.v`

````verilog
//==========================================================
// 文件名  : branch_unit.v
// 模块名  : branch_unit
// 功能    : 分支条件比较：beq 相等跳，bne 不等跳
// 作者    : 员工四（独立全流程）
// 日期    : 2026-12-01
// 接口版本: v1.0（docs/interface.md §2.7）
// 说明    : 真模块，不是一根线。branch_op=11 是非法编码，给安全值 0。
//==========================================================
`timescale 1ns / 1ps

module branch_unit (
    input  wire [31:0] a,
    input  wire [31:0] b,
    input  wire [1:0]  branch_op,
    output reg         taken
);

    always @(*) begin
        case (branch_op)
            2'b00: taken = 1'b0;            // 不分支
            2'b01: taken = (a == b);        // beq
            2'b10: taken = (a != b);        // bne
            default: taken = 1'b0;          // 非法编码
        endcase
    end

endmodule
````

## `rtl/cpu_top.v`

````verilog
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
````

## `rtl/decoder.v`

````verilog
//==========================================================
// 文件名  : decoder.v
// 模块名  : decoder
// 功能    : 10 条指令的主译码器，直接输出 8 个控制信号
// 作者    : 员工四（独立全流程）
// 日期    : 2026-12-01
// 接口版本: v1.0（docs/interface.md §2.3）
// 说明    : 真值表在 docs/research_notes.md 表 3。默认先给安全值
//           （不写寄存器、不写内存、不跳），再按 opcode 覆盖，
//           非法指令自然落回安全值，不会推断锁存器。
//           beq/bne/jal 的 alu_op=000、alu_b_sel=1 是硬要求，不是「不关心」。
//
//----------------------------------------------------------
// 控制信号真值表（本设计的「一句话规格」，答辩可直接照着讲）
//
//   指令   opcode    reg_we mem_we wb_sel imm_sel alu_op alu_b_sel branch_op jump
//   add    0110011     1      0      00     00     000      0        00       0
//   sub    0110011     1      0      00     00     001      0        00       0
//   and    0110011     1      0      00     00     010      0        00       0
//   or     0110011     1      0      00     00     011      0        00       0
//   addi   0010011     1      0      00     00     000      1        00       0
//   lw     0000011     1      0      01     00     000      1        00       0
//   sw     0100011     0      1      00     01     000      1        00       0
//   beq    1100011     0      0      --     10     000      1        01       0
//   bne    1100011     0      0      --     10     000      1        10       0
//   jal    1101111     1      0      10     11     000      1        00       1
//
// 三条读法（对应 docs/interface.md §3.1~§3.4）：
//   reg_we    ：这条指令要不要写寄存器堆（sw / beq / bne 不写）
//   mem_we    ：要不要写数据存储器（十条里只有 sw 是 1）
//   wb_sel    ：00 取 ALU 结果 / 01 取内存读出 / 10 取 PC+4（只有 jal 用 10）
//   imm_sel   ：00 I 型 / 01 S 型 / 10 B 型 / 11 J 型
//   alu_op    ：000 加 / 001 减 / 010 与 / 011 或
//   alu_b_sel ：0 取 rs2 / 1 取立即数
//   branch_op ：00 不分支 / 01 beq / 10 bne
//   jump      ：1 表示无条件跳（只有 jal）
//
// 注意 wb_sel 里的「10」是十条指令里唯一必须存在的编码：
// jal 要写回 PC+4，而 ALU 那一路算出来的是跳转目标，两个数不在一根线上，
// 只能用 wb_sel 去选。所以 wb_sel 至少 2 位——这是架构决定的硬约束。
//==========================================================
`timescale 1ns / 1ps

module decoder (
    input  wire [31:0] instr,
    output reg         reg_we,
    output reg         mem_we,
    output reg  [1:0]  wb_sel,
    output reg  [1:0]  imm_sel,
    output reg  [2:0]  alu_op,
    output reg         alu_b_sel,
    output reg  [1:0]  branch_op,
    output reg         jump
);

    // 字段别名，只为本文件可读，不改变端口
    wire [6:0] opcode = instr[6:0];
    wire [2:0] funct3 = instr[14:12];
    wire [6:0] funct7 = instr[31:25];

    always @(*) begin
        // ---------------- 默认：安全值 ----------------
        reg_we    = 1'b0;
        mem_we    = 1'b0;
        wb_sel    = 2'b00;
        imm_sel   = 2'b00;
        alu_op    = 3'b000;
        alu_b_sel = 1'b0;
        branch_op = 2'b00;
        jump      = 1'b0;

        case (opcode)
            // ---------------- I 型：addi ----------------
            7'b0010011: begin
                if (funct3 == 3'b000) begin
                    reg_we    = 1'b1;
                    wb_sel    = 2'b00;
                    imm_sel   = 2'b00;
                    alu_op    = 3'b000;
                    alu_b_sel = 1'b1;
                end
            end

            // ---------------- R 型：add / sub / and / or ----------------
            7'b0110011: begin
                reg_we    = 1'b1;
                wb_sel    = 2'b00;
                imm_sel   = 2'b00;      // 安全值，B 口不选立即数
                alu_b_sel = 1'b0;
                case (funct3)
                    3'b000: begin
                        if (funct7 == 7'b0100000) begin
                            alu_op = 3'b001;    // sub
                        end else if (funct7 == 7'b0000000) begin
                            alu_op = 3'b000;    // add
                        end else begin
                            reg_we = 1'b0;      // 非法 funct7
                            alu_op = 3'b000;
                        end
                    end
                    3'b111: alu_op = 3'b010;    // and
                    3'b110: alu_op = 3'b011;    // or
                    default: begin
                        reg_we = 1'b0;
                        alu_op = 3'b000;
                    end
                endcase
            end

            // ---------------- I 型：lw ----------------
            7'b0000011: begin
                if (funct3 == 3'b010) begin
                    reg_we    = 1'b1;
                    wb_sel    = 2'b01;
                    imm_sel   = 2'b00;
                    alu_op    = 3'b000;
                    alu_b_sel = 1'b1;
                end
            end

            // ---------------- S 型：sw ----------------
            7'b0100011: begin
                if (funct3 == 3'b010) begin
                    mem_we    = 1'b1;
                    wb_sel    = 2'b00;      // 安全值，reg_we=0 写不进去
                    imm_sel   = 2'b01;
                    alu_op    = 3'b000;
                    alu_b_sel = 1'b1;
                end
            end

            // ---------------- B 型：beq / bne ----------------
            7'b1100011: begin
                imm_sel   = 2'b10;
                alu_op    = 3'b000;         // 目标地址 = pc + imm
                alu_b_sel = 1'b1;
                case (funct3)
                    3'b000: branch_op = 2'b01;  // beq
                    3'b001: branch_op = 2'b10;  // bne
                    default: branch_op = 2'b00; // 非法分支按不跳
                endcase
            end

            // ---------------- J 型：jal ----------------
            7'b1101111: begin
                reg_we    = 1'b1;
                wb_sel    = 2'b10;          // 写回 PC+4
                imm_sel   = 2'b11;
                alu_op    = 3'b000;         // 目标地址 = pc + imm
                alu_b_sel = 1'b1;
                jump      = 1'b1;
            end

            // ---------------- 其他：保持安全值 ----------------
            default: begin
                reg_we    = 1'b0;
                mem_we    = 1'b0;
                wb_sel    = 2'b00;
                imm_sel   = 2'b00;
                alu_op    = 3'b000;
                alu_b_sel = 1'b0;
                branch_op = 2'b00;
                jump      = 1'b0;
            end
        endcase
    end

endmodule
````

## `rtl/dmem.v`

````verilog
//==========================================================
// 文件名  : dmem.v
// 模块名  : dmem
// 功能    : 64 字 x 32 位数据存储器（RAM），组合读、上升沿写
// 作者    : 员工四（独立全流程）
// 日期    : 2026-12-01
// 接口版本: v1.0（docs/interface.md §2.8）
// 说明    : 字节地址 -> 字下标取 addr[7:2]；写必须判 mem_we，
//           否则每条指令都会往内存写垃圾。读是组合的，不能加时钟。
//==========================================================
`timescale 1ns / 1ps

module dmem (
    input  wire        clk,
    input  wire        mem_we,
    input  wire [31:0] addr,
    input  wire [31:0] wdata,
    output wire [31:0] rdata
);

    reg [31:0] mem [0:63];

    integer i;

    initial begin
        for (i = 0; i < 64; i = i + 1) begin
            mem[i] = 32'd0;
        end
    end

    // 组合读
    assign rdata = mem[addr[7:2]];

    // 时序写：只在时钟上升沿且写使能为 1 时写
    always @(posedge clk) begin
        if (mem_we) begin
            mem[addr[7:2]] <= wdata;
        end
    end

endmodule
````

## `rtl/imem.v`

````verilog
//==========================================================
// 文件名  : imem.v
// 模块名  : imem
// 功能    : 64 字 x 32 位指令存储器（ROM），组合读
// 作者    : 员工四（独立全流程）
// 日期    : 2026-12-01
// 接口版本: v1.0（docs/interface.md §2.2）
// 说明    : 字节地址 -> 字下标取 addr[7:2]；64 字 = 256 B。
//           上电先全部填成 nop（0x00000013），程序由 testbench 用
//           $readmemh 灌进 u_imem.mem（层次引用，见 tb/tb_cpu_top.v）。
//           不在这里写死绝对路径：Vivado 的仿真工作目录是 xsim 子目录，
//           相对路径会静默读不到，绝对路径换台机器就失效。
//==========================================================
`timescale 1ns / 1ps

module imem (
    input  wire [31:0] addr,
    output wire [31:0] instr
);

    reg [31:0] mem [0:63];

    integer i;

    // 未加载的单元填 nop：取指越过程序末尾时不会跑出 X，而是空转
    initial begin
        for (i = 0; i < 64; i = i + 1) begin
            mem[i] = 32'h0000_0013;
        end
    end

    // 组合读：单周期要求同一拍内取到指令
    assign instr = mem[addr[7:2]];

endmodule
````

## `rtl/imm_gen.v`

````verilog
//==========================================================
// 文件名  : imm_gen.v
// 模块名  : imm_gen
// 功能    : I / S / B / J 四种格式的立即数生成，统一符号扩展到 32 位
// 作者    : 员工四（独立全流程）
// 日期    : 2026-12-01
// 接口版本: v1.0（docs/interface.md §2.4）
// 说明    : 位切片表达式逐字取自 docs/research_notes.md 表 2，已用表 2.2
//           的 15 条机器码回代验证。B / J 型位序是打乱的，末尾必须补 1'b0。
//
//----------------------------------------------------------
// 四种格式的立即数在指令里被切成了什么样
//
//   I 型（addi / lw）：imm[11:0] 本来就连续，直接取 [31:20]
//       31            20 19   15 14 12 11    7 6      0
//       [   imm[11:0]   ][ rs1 ][funct3][  rd  ][opcode]
//
//   S 型（sw）：imm 被劈成两段，高 7 位在 [31:25]，低 5 位在 [11:7]
//       31      25 24   20 19   15 14 12 11    7 6      0
//       [imm11:5 ][ rs2  ][ rs1 ][funct3][imm4:0 ][opcode]
//
//   B 型（beq / bne）：最碎，而且 imm[0] 恒为 0（指令按 2 字节对齐）
//       31 30      25 24   20 19   15 14 12 11  8 7 6      0
//       [12][10:5  ][ rs2  ][ rs1 ][funct3][4:1][11][opcode]
//        拼回去：{instr[31], instr[7], instr[30:25], instr[11:8], 1'b0}
//
//   J 型（jal）：同样打乱，imm[0] 恒为 0
//       31 30      21 20 19      12 11    7 6      0
//       [20][10:1  ][11][19:12  ][  rd  ][opcode]
//        拼回去：{instr[31], instr[19:12], instr[20], instr[30:21], 1'b0}
//
// 为什么每条都要补 1'b0：
//   分支/跳转目标永远是 2 字节对齐，最低位恒 0，编码时干脆不存，解码时补回来。
//   漏掉这个 0，跳转目标会整体偏 1 字节，pc 直接跑飞。
//
// 为什么统一符号扩展（复制 instr[31] 填高位）：
//   立即数是有符号的。addi x5,x0,-1 必须得到 0xFFFFFFFF 而不是 0x00000FFF。
//==========================================================
`timescale 1ns / 1ps

module imm_gen (
    input  wire [31:0] instr,
    input  wire [1:0]  imm_sel,
    output reg  [31:0] imm
);

    always @(*) begin
        case (imm_sel)
            // I 型：addi / lw
            2'b00: imm = {{20{instr[31]}}, instr[31:20]};
            // S 型：sw
            2'b01: imm = {{20{instr[31]}}, instr[31:25], instr[11:7]};
            // B 型：beq / bne
            2'b10: imm = {{19{instr[31]}}, instr[31], instr[7],
                          instr[30:25], instr[11:8], 1'b0};
            // J 型：jal
            2'b11: imm = {{11{instr[31]}}, instr[31], instr[19:12],
                          instr[20], instr[30:21], 1'b0};
            default: imm = 32'd0;
        endcase
    end

endmodule
````

## `rtl/pc.v`

````verilog
//==========================================================
// 文件名  : pc.v
// 模块名  : pc
// 功能    : 32 位程序计数器，异步低有效复位，每个上升沿装入 pc_next
// 作者    : 员工四（独立全流程）
// 日期    : 2026-12-01
// 接口版本: v1.0（docs/interface.md §2.1）
// 说明    : 端口逐字照契约。复位期间 pc = 0，释放后每拍随 pc_next 更新。
//==========================================================
`timescale 1ns / 1ps

module pc (
    input  wire        clk,
    input  wire        rst_n,
    input  wire [31:0] pc_next,
    output reg  [31:0] pc
);

    // 异步低有效复位：rst_n 一拉低立刻回 0，不等时钟沿
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            pc <= 32'd0;
        end else begin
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
//==========================================================
// 文件名  : tb_alu.v
// 模块名  : tb_alu
// 功能    : alu 单元测试：加 / 减 / 与 / 或 / 非法码回 0
// 作者    : 员工四（独立全流程）
// 日期    : 2026-12-01
//==========================================================
`timescale 1ns / 1ps

module tb_alu;

    reg  [31:0] a;
    reg  [31:0] b;
    reg  [2:0]  alu_op;
    wire [31:0] y;

    integer err_cnt;

    alu u_alu (
        .a      (a),
        .b      (b),
        .alu_op (alu_op),
        .y      (y)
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

        a = 32'd5; b = 32'd3;
        alu_op = 3'b000; #1; check("5 + 3", y, 32'd8);
        alu_op = 3'b001; #1; check("5 - 3", y, 32'd2);
        alu_op = 3'b010; #1; check("5 & 3", y, 32'd1);
        alu_op = 3'b011; #1; check("5 | 3", y, 32'd7);

        // 进位 / 借位 / 负数
        a = 32'hFFFF_FFFF; b = 32'h0000_0001;
        alu_op = 3'b000; #1; check("0xFFFFFFFF + 1", y, 32'h0000_0000);

        a = 32'd1; b = 32'd2;
        alu_op = 3'b001; #1; check("1 - 2（-1）", y, 32'hFFFF_FFFF);

        a = 32'd3; b = 32'd15;
        alu_op = 3'b010; #1; check("3 & 15", y, 32'd3);
        alu_op = 3'b011; #1; check("3 | 15", y, 32'd15);

        // 非法运算码必须给 0，不能保留上一个结果（否则综合出锁存器）
        alu_op = 3'b111; #1; check("非法 alu_op=111", y, 32'h0000_0000);

        if (err_cnt == 0)
            $display("=== tb_alu PASS: 0 error ===");
        else
            $display("=== tb_alu FAIL: %0d error ===", err_cnt);

        $finish;
    end

endmodule
````

## `tb/tb_branch_unit.v`

````verilog
//==========================================================
// 文件名  : tb_branch_unit.v
// 模块名  : tb_branch_unit
// 功能    : branch_unit 单元测试：00 不跳 / 01 beq / 10 bne / 11 非法
// 作者    : 员工四（独立全流程）
// 日期    : 2026-12-01
//==========================================================
`timescale 1ns / 1ps

module tb_branch_unit;

    reg  [31:0] a;
    reg  [31:0] b;
    reg  [1:0]  branch_op;
    wire        taken;

    integer err_cnt;

    branch_unit u_branch_unit (
        .a         (a),
        .b         (b),
        .branch_op (branch_op),
        .taken     (taken)
    );

    task check;
        input [127:0] name;
        input         got;
        input         exp;
        begin
            if (got !== exp) begin
                $display("FAIL: %0s  got=%b  exp=%b", name, got, exp);
                err_cnt = err_cnt + 1;
            end else begin
                $display("PASS: %0s  = %b", name, got);
            end
        end
    endtask

    initial begin
        err_cnt = 0;

        a = 32'd5; b = 32'd5;
        branch_op = 2'b00; #1; check("00 不跳（相等也一样）", taken, 1'b0);
        branch_op = 2'b01; #1; check("01 beq 相等", taken, 1'b1);
        branch_op = 2'b10; #1; check("10 bne 相等", taken, 1'b0);
        branch_op = 2'b11; #1; check("11 非法", taken, 1'b0);

        a = 32'd5; b = 32'd6;
        branch_op = 2'b01; #1; check("01 beq 不等", taken, 1'b0);
        branch_op = 2'b10; #1; check("10 bne 不等", taken, 1'b1);

        if (err_cnt == 0)
            $display("=== tb_branch_unit PASS: 0 error ===");
        else
            $display("=== tb_branch_unit FAIL: %0d error ===", err_cnt);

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
//==========================================================
// 文件名  : tb_decoder.v
// 模块名  : tb_decoder
// 功能    : decoder 单元测试：10 条指令 + 非法指令的 8 个控制信号
// 作者    : 员工四（独立全流程）
// 日期    : 2026-12-01
// 预期    : 与 docs/research_notes.md 表 3 逐行一致；
//           非法指令全部回安全值；jal x0 仍 reg_we=1（由 regfile 丢弃写）
//==========================================================
`timescale 1ns / 1ps

module tb_decoder;

    reg  [31:0] instr;
    wire        reg_we;
    wire        mem_we;
    wire [1:0]  wb_sel;
    wire [1:0]  imm_sel;
    wire [2:0]  alu_op;
    wire        alu_b_sel;
    wire [1:0]  branch_op;
    wire        jump;

    integer err_cnt;

    decoder u_decoder (
        .instr     (instr),
        .reg_we    (reg_we),
        .mem_we    (mem_we),
        .wb_sel    (wb_sel),
        .imm_sel   (imm_sel),
        .alu_op    (alu_op),
        .alu_b_sel (alu_b_sel),
        .branch_op (branch_op),
        .jump      (jump)
    );

    task check_ctrl;
        input [127:0] name;
        input         e_reg_we;
        input         e_mem_we;
        input [1:0]   e_wb_sel;
        input [1:0]   e_imm_sel;
        input [2:0]   e_alu_op;
        input         e_alu_b_sel;
        input [1:0]   e_branch_op;
        input         e_jump;
        integer       bad;
        begin
            bad = 0;
            if (reg_we    !== e_reg_we)    bad = bad + 1;
            if (mem_we    !== e_mem_we)    bad = bad + 1;
            if (wb_sel    !== e_wb_sel)    bad = bad + 1;
            if (imm_sel   !== e_imm_sel)   bad = bad + 1;
            if (alu_op    !== e_alu_op)    bad = bad + 1;
            if (alu_b_sel !== e_alu_b_sel) bad = bad + 1;
            if (branch_op !== e_branch_op) bad = bad + 1;
            if (jump      !== e_jump)      bad = bad + 1;

            if (bad != 0) begin
                $display("FAIL: %0s", name);
                $display("      got reg_we=%b mem_we=%b wb=%b imm=%b alu=%b bsel=%b br=%b jump=%b",
                         reg_we, mem_we, wb_sel, imm_sel, alu_op, alu_b_sel, branch_op, jump);
                $display("      exp reg_we=%b mem_we=%b wb=%b imm=%b alu=%b bsel=%b br=%b jump=%b",
                         e_reg_we, e_mem_we, e_wb_sel, e_imm_sel, e_alu_op, e_alu_b_sel, e_branch_op, e_jump);
                err_cnt = err_cnt + 1;
            end else begin
                $display("PASS: %0s", name);
            end
        end
    endtask

    initial begin
        err_cnt = 0;

        // addi x1, x0, 5
        instr = 32'h0050_0093; #1;
        check_ctrl("addi", 1, 0, 2'b00, 2'b00, 3'b000, 1, 2'b00, 0);

        // add x3, x1, x2
        instr = 32'h0020_81B3; #1;
        check_ctrl("add", 1, 0, 2'b00, 2'b00, 3'b000, 0, 2'b00, 0);

        // sub x3, x1, x2
        instr = 32'h4020_81B3; #1;
        check_ctrl("sub", 1, 0, 2'b00, 2'b00, 3'b001, 0, 2'b00, 0);

        // and x3, x1, x2
        instr = 32'h0020_F1B3; #1;
        check_ctrl("and", 1, 0, 2'b00, 2'b00, 3'b010, 0, 2'b00, 0);

        // or x3, x1, x2
        instr = 32'h0020_E1B3; #1;
        check_ctrl("or", 1, 0, 2'b00, 2'b00, 3'b011, 0, 2'b00, 0);

        // lw x6, -4(x7)
        instr = 32'hFFC3_A303; #1;
        check_ctrl("lw", 1, 0, 2'b01, 2'b00, 3'b000, 1, 2'b00, 0);

        // sw x3, 0(x0)
        instr = 32'h0030_2023; #1;
        check_ctrl("sw", 0, 1, 2'b00, 2'b01, 3'b000, 1, 2'b00, 0);

        // beq x1, x2, 8
        instr = 32'h0020_8463; #1;
        check_ctrl("beq", 0, 0, 2'b00, 2'b10, 3'b000, 1, 2'b01, 0);

        // bne x3, x4, 2046
        instr = 32'h7E41_9F63; #1;
        check_ctrl("bne", 0, 0, 2'b00, 2'b10, 3'b000, 1, 2'b10, 0);

        // jal x1, 8
        instr = 32'h0080_00EF; #1;
        check_ctrl("jal", 1, 0, 2'b10, 2'b11, 3'b000, 1, 2'b00, 1);

        // jal x0, 8：rd=0 由 regfile 保护，decoder 仍给 reg_we=1
        instr = 32'h0080_006F; #1;
        check_ctrl("jal x0（regfile 丢弃写）", 1, 0, 2'b10, 2'b11, 3'b000, 1, 2'b00, 1);

        // 非法指令必须全部回安全值
        instr = 32'hFFFF_FFFF; #1;
        check_ctrl("非法指令", 0, 0, 2'b00, 2'b00, 3'b000, 0, 2'b00, 0);

        // R 型里 funct7 非法的 add 不能被当成 add
        instr = 32'h0220_81B3; #1;
        check_ctrl("非法 funct7", 0, 0, 2'b00, 2'b00, 3'b000, 0, 2'b00, 0);

        if (err_cnt == 0)
            $display("=== tb_decoder PASS: 0 error ===");
        else
            $display("=== tb_decoder FAIL: %0d error ===", err_cnt);

        $finish;
    end

endmodule
````

## `tb/tb_dmem.v`

````verilog
//==========================================================
// 文件名  : tb_dmem.v
// 模块名  : tb_dmem
// 功能    : dmem 单元测试：组合读、上升沿写、mem_we 判据、addr[7:2]
// 作者    : 员工四（独立全流程）
// 日期    : 2026-12-01
// 预期    : 写完立刻能组合读到；mem_we=0 时写不进去；
//           0x0B 与 0x08 指向同一个字
//==========================================================
`timescale 1ns / 1ps

module tb_dmem;

    reg         clk;
    reg         mem_we;
    reg  [31:0] addr;
    reg  [31:0] wdata;
    wire [31:0] rdata;

    integer err_cnt;

    dmem u_dmem (
        .clk   (clk),
        .mem_we(mem_we),
        .addr  (addr),
        .wdata (wdata),
        .rdata (rdata)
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
        mem_we  = 1'b0;
        addr    = 32'h0000_0008;
        wdata   = 32'hDEAD_BEEF;

        #1;
        check("初始值", rdata, 32'h0000_0000);

        // mem_we=0：即使有时钟沿也不许写
        @(posedge clk);
        #1;
        check("mem_we=0 不写", rdata, 32'h0000_0000);

        // 正常写：上升沿写入，之后组合读立刻可见
        mem_we = 1'b1;
        @(posedge clk);
        #1;
        check("写入后 rdata", rdata, 32'hDEAD_BEEF);

        mem_we = 1'b0;
        wdata  = 32'h1111_1111;
        @(posedge clk);
        #1;
        check("撤掉 mem_we 后保持", rdata, 32'hDEAD_BEEF);

        // 字节地址 0x0B 与 0x08 是同一个字
        addr = 32'h0000_000B;
        #1;
        check("addr 0x0B 同字", rdata, 32'hDEAD_BEEF);

        // 写另一个字，互不影响
        addr   = 32'h0000_000C;
        wdata  = 32'h0000_0055;
        mem_we = 1'b1;
        @(posedge clk);
        #1;
        mem_we = 1'b0;
        check("addr 0x0C 写入", rdata, 32'h0000_0055);

        addr = 32'h0000_0008;
        #1;
        check("addr 0x08 未被覆盖", rdata, 32'hDEAD_BEEF);

        if (err_cnt == 0)
            $display("=== tb_dmem PASS: 0 error ===");
        else
            $display("=== tb_dmem FAIL: %0d error ===", err_cnt);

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
//==========================================================
// 文件名  : tb_imm_gen.v
// 模块名  : tb_imm_gen
// 功能    : imm_gen 单元测试：用 research_notes 表 2.2 的 15 条机器码回代
// 作者    : 员工四（独立全流程）
// 日期    : 2026-12-01
// 预期    : 每条立即数还原值与表 2.2 完全一致，含负数与 B/J 边界值
//==========================================================
`timescale 1ns / 1ps

module tb_imm_gen;

    reg  [31:0] instr;
    reg  [1:0]  imm_sel;
    wire [31:0] imm;

    integer err_cnt;

    imm_gen u_imm_gen (
        .instr   (instr),
        .imm_sel (imm_sel),
        .imm     (imm)
    );

    task check;
        input [127:0] name;
        input [31:0]  got;
        input [31:0]  exp;
        begin
            if (got !== exp) begin
                $display("FAIL: %0s  got=0x%08X (%0d)  exp=0x%08X (%0d)",
                         name, got, $signed(got), exp, $signed(exp));
                err_cnt = err_cnt + 1;
            end else begin
                $display("PASS: %0s  = 0x%08X (%0d)", name, got, $signed(got));
            end
        end
    endtask

    initial begin
        err_cnt = 0;

        // ---- I 型 ----
        instr = 32'h0050_0093; imm_sel = 2'b00; #1;
        check("addi x1,x0,5", imm, 32'd5);

        instr = 32'h0030_0113; imm_sel = 2'b00; #1;
        check("addi x2,x0,3", imm, 32'd3);

        instr = 32'h0080_0093; imm_sel = 2'b00; #1;
        check("addi x1,x0,8", imm, 32'd8);

        instr = 32'h0000_0013; imm_sel = 2'b00; #1;
        check("nop", imm, 32'd0);

        instr = 32'hFFF0_0293; imm_sel = 2'b00; #1;
        check("addi x5,x0,-1", imm, 32'hFFFF_FFFF);

        instr = 32'hFFC3_A303; imm_sel = 2'b00; #1;
        check("lw x6,-4(x7)", imm, 32'hFFFF_FFFC);

        // ---- S 型 ----
        instr = 32'h0030_2023; imm_sel = 2'b01; #1;
        check("sw x3,0(x0)", imm, 32'd0);

        instr = 32'h0010_2023; imm_sel = 2'b01; #1;
        check("sw x1,0(x0)", imm, 32'd0);

        instr = 32'h0084_A623; imm_sel = 2'b01; #1;
        check("sw x8,12(x9)", imm, 32'd12);

        // ---- B 型 ----
        instr = 32'h0020_8463; imm_sel = 2'b10; #1;
        check("beq x1,x2,8", imm, 32'd8);

        instr = 32'hFE20_88E3; imm_sel = 2'b10; #1;
        check("beq x1,x2,-16", imm, 32'hFFFF_FFF0);

        instr = 32'h7E41_9F63; imm_sel = 2'b10; #1;
        check("bne x3,x4,2046", imm, 32'd2046);

        // ---- J 型 ----
        instr = 32'h0080_00EF; imm_sel = 2'b11; #1;
        check("jal x1,8", imm, 32'd8);

        instr = 32'h801F_F06F; imm_sel = 2'b11; #1;
        check("jal x0,-2048", imm, 32'hFFFF_F800);

        instr = 32'h7FFF_F0EF; imm_sel = 2'b11; #1;
        check("jal x1,1048574", imm, 32'd1_048_574);

        if (err_cnt == 0)
            $display("=== tb_imm_gen PASS: 0 error ===");
        else
            $display("=== tb_imm_gen FAIL: %0d error ===", err_cnt);

        $finish;
    end

endmodule
````

## `tb/tb_pc.v`

````verilog
//==========================================================
// 文件名  : tb_pc.v
// 模块名  : tb_pc
// 功能    : pc 单元测试：异步复位、每拍装 pc_next
// 作者    : 员工四（独立全流程）
// 日期    : 2026-12-01
// 预期    : 复位期间 pc=0；释放后 pc 依次等于 pc_next；中途拉低 rst_n 立即回 0
//==========================================================
`timescale 1ns / 1ps

module tb_pc;

    reg         clk;
    reg         rst_n;
    reg  [31:0] pc_next;
    wire [31:0] pc;

    integer err_cnt;

    pc u_pc (
        .clk     (clk),
        .rst_n   (rst_n),
        .pc_next (pc_next),
        .pc      (pc)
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
        rst_n   = 1'b0;
        pc_next = 32'h0000_0100;

        #12;
        check("复位期间 pc", pc, 32'h0000_0000);

        // 释放复位：下一个上升沿装 0x100
        @(negedge clk);
        rst_n = 1'b1;

        @(posedge clk);
        #1;
        check("第 1 拍 pc", pc, 32'h0000_0100);

        pc_next = 32'h0000_0104;
        @(posedge clk);
        #1;
        check("第 2 拍 pc", pc, 32'h0000_0104);

        pc_next = 32'h0000_0108;
        @(posedge clk);
        #1;
        check("第 3 拍 pc", pc, 32'h0000_0108);

        // 异步复位：不等时钟沿，拉低后 #1 就应回 0
        rst_n = 1'b0;
        #1;
        check("异步复位后 pc", pc, 32'h0000_0000);

        if (err_cnt == 0)
            $display("=== tb_pc PASS: 0 error ===");
        else
            $display("=== tb_pc FAIL: %0d error ===", err_cnt);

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
# 接口契约 v1.0（冻结版）

> **这是全组唯一的宪法。**
> 任何人交上来的模块，端口必须与本文件**逐字一致**：名字、方向、位宽、顺序。不一致就退回，没有例外。
> **修改权限：只有集成 owner 能改本文件**。修改流程见文末。

- 版本：v1.0
- 冻结日期：2026-12-01
- 维护人：集成（待指定）
- 依据：讲义《RISC-V 单周期 CPU 零基础入门讲义》表 8 / 表 9

---

## 1. 全局约定（比端口更容易出事）

| 项目 | 约定 | 为什么 |
| --- | --- | --- |
| 复位信号 | `rst_n`，**低有效**，**异步**：`always @(posedge clk or negedge rst_n)` | 极性混用是最难查的 bug，全组必须一致 |
| 存储器读 | **组合读**：`assign rdata = mem[addr[7:2]]` | 加一级时钟，单周期就不成立，一条指令要拆成两拍 |
| 存储器写 | `posedge clk`，且必须 `we == 1` 才写 | 不判使能，每条指令都会往内存写垃圾 |
| 地址单位 | 全部按**字节**传递；存储器内部取 `addr[7:2]` | PC 是字节地址，数组是字编号，差一个右移 2 位 |
| 寄存器堆 | 读组合、写时序；`rs == 0` 返回 0，`rd == 0` 忽略写 | x0 的两处保护，缺一不可 |
| 端口顺序 | `clk, rst_n, 输入…, 输出…` | 顺序统一，例化时不容易接错 |
| 命名 | 数据加 `_data`，地址加 `_addr`，使能加 `_we` | 看名字就知道是什么 |
| 语言 | **纯 Verilog-2001**，禁用 SystemVerilog | Vivado 混用会报奇怪的语法错 |
| 缩进 | 4 空格，不用 Tab | — |
| 编码 | UTF-8 无 BOM | 防止中文注释乱码 |
| 赋值 | 时序块 `<=`，组合块 `=` | 混用会出极难查的怪问题 |

---

## 2. 模块端口清单（逐字照抄）

### 2.1 `pc`（`rtl/pc.v`）

| 端口 | 方向 | 位宽 | 含义 |
| --- | --- | --- | --- |
| `clk` | 输入 | 1 | 时钟 |
| `rst_n` | 输入 | 1 | 复位，低有效 |
| `pc_next` | 输入 | 32 | 下一条指令地址 |
| `pc` | 输出 | 32 | 当前指令地址 |

```verilog
module pc (
    input  wire        clk,
    input  wire        rst_n,
    input  wire [31:0] pc_next,
    output reg  [31:0] pc
);
```

### 2.2 `imem`（`rtl/imem.v`）

| 端口 | 方向 | 位宽 | 含义 |
| --- | --- | --- | --- |
| `addr` | 输入 | 32 | 字节地址 |
| `instr` | 输出 | 32 | 取出的指令 |

```verilog
module imem (
    input  wire [31:0] addr,
    output wire [31:0] instr
);
```

### 2.3 `decoder`（`rtl/decoder.v`）

| 端口 | 方向 | 位宽 | 含义 |
| --- | --- | --- | --- |
| `instr` | 输入 | 32 | 当前指令 |
| `reg_we` | 输出 | 1 | 写寄存器堆使能 |
| `mem_we` | 输出 | 1 | 写数据存储器使能 |
| `wb_sel` | 输出 | 2 | 写回来源选择 |
| `imm_sel` | 输出 | 2 | 立即数格式选择 |
| `alu_op` | 输出 | 3 | ALU 运算码 |
| `alu_b_sel` | 输出 | 1 | ALU 第二输入选择 |
| `branch_op` | 输出 | 2 | 分支类型 |
| `jump` | 输出 | 1 | jal 标志 |

```verilog
module decoder (
    input  wire [31:0] instr,
    output reg         reg_we,
    output reg         mem_we,
    output reg  [1:0]  wb_sel,
    output reg  [1:0]  imm_sel,
    output reg  [2:0]  alu_op,
    output reg         alu_b_sel,
    output reg  [1:0]  branch_op,
    output reg         jump
);
```

### 2.4 `imm_gen`（`rtl/imm_gen.v`）

| 端口 | 方向 | 位宽 | 含义 |
| --- | --- | --- | --- |
| `instr` | 输入 | 32 | 当前指令 |
| `imm_sel` | 输入 | 2 | 立即数格式 |
| `imm` | 输出 | 32 | 扩展后的立即数 |

```verilog
module imm_gen (
    input  wire [31:0] instr,
    input  wire [1:0]  imm_sel,
    output reg  [31:0] imm
);
```

### 2.5 `regfile`（`rtl/regfile.v`）

| 端口 | 方向 | 位宽 | 含义 |
| --- | --- | --- | --- |
| `clk` | 输入 | 1 | 时钟 |
| `reg_we` | 输入 | 1 | 写使能 |
| `rs1` | 输入 | 5 | 第一个读寄存器号 |
| `rs2` | 输入 | 5 | 第二个读寄存器号 |
| `rd` | 输入 | 5 | 写寄存器号 |
| `wdata` | 输入 | 32 | 写回数据 |
| `rs1_data` | 输出 | 32 | 第一个操作数 |
| `rs2_data` | 输出 | 32 | 第二个操作数 |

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

| 端口 | 方向 | 位宽 | 含义 |
| --- | --- | --- | --- |
| `a` | 输入 | 32 | 第一个操作数 |
| `b` | 输入 | 32 | 第二个操作数 |
| `alu_op` | 输入 | 3 | 运算码 |
| `y` | 输出 | 32 | 运算结果 |

```verilog
module alu (
    input  wire [31:0] a,
    input  wire [31:0] b,
    input  wire [2:0]  alu_op,
    output reg  [31:0] y
);
```

### 2.7 `branch_unit`（`rtl/branch_unit.v`）

| 端口 | 方向 | 位宽 | 含义 |
| --- | --- | --- | --- |
| `a` | 输入 | 32 | 比较数 1 |
| `b` | 输入 | 32 | 比较数 2 |
| `branch_op` | 输入 | 2 | 比较类型 |
| `taken` | 输出 | 1 | 是否跳转 |

```verilog
module branch_unit (
    input  wire [31:0] a,
    input  wire [31:0] b,
    input  wire [1:0]  branch_op,
    output reg         taken
);
```

### 2.8 `dmem`（`rtl/dmem.v`）

| 端口 | 方向 | 位宽 | 含义 |
| --- | --- | --- | --- |
| `clk` | 输入 | 1 | 时钟 |
| `mem_we` | 输入 | 1 | 写使能 |
| `addr` | 输入 | 32 | 字节地址 |
| `wdata` | 输入 | 32 | 写入数据 |
| `rdata` | 输出 | 32 | 读出的数据 |

```verilog
module dmem (
    input  wire        clk,
    input  wire        mem_we,
    input  wire [31:0] addr,
    input  wire [31:0] wdata,
    output wire [31:0] rdata
);
```

### 2.9 `cpu_top`（`rtl/cpu_top.v`）

| 端口 | 方向 | 位宽 | 含义 |
| --- | --- | --- | --- |
| `clk` | 输入 | 1 | 时钟 |
| `rst_n` | 输入 | 1 | 复位 |
| `pc` | 输出 | 32 | 仅供波形观察 |
| `instr` | 输出 | 32 | 仅供波形观察 |
| `alu_y` | 输出 | 32 | 仅供波形观察 |
| `mem_we` | 输出 | 1 | 仅供波形观察 |
| `mem_addr` | 输出 | 32 | 仅供波形观察 |
| `mem_wdata` | 输出 | 32 | 仅供波形观察 |
| `mem_rdata` | 输出 | 32 | 仅供波形观察 |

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

> `cpu_top` 里**几乎没有逻辑**，只有三件事：例化 8 个子模块（第 9 个是 `cpu_top` 自己）、连线、算 A 口/B 口/写回/PC 四个选择。
> 全项目只有集成一个人能改它。

---

## 3. 控制信号编码表（decoder 的真值表）

### 3.1 `imm_sel`（2 位）

| 值 | 格式 | 用户 |
| --- | --- | --- |
| `2'b00` | I 型 | addi、lw |
| `2'b01` | S 型 | sw |
| `2'b10` | B 型 | beq、bne |
| `2'b11` | J 型 | jal |

### 3.2 `alu_op`（3 位）

| 值 | 运算 |
| --- | --- |
| `3'b000` | 加 |
| `3'b001` | 减 |
| `3'b010` | 与 |
| `3'b011` | 或 |
| 其他 | 输出 0 |

### 3.3 `wb_sel`（2 位，**必须是 2 位**）

| 值 | 写回来源 | 用户 |
| --- | --- | --- |
| `2'b00` | ALU 结果 | addi、add、sub、and、or |
| `2'b01` | 内存读出的数 | lw |
| `2'b10` | PC+4 | jal |

> 只用 1 位二选一，`jal` 永远做不出来。这个坑往往到第五周才发现。

### 3.4 `alu_b_sel`（1 位）

| 值 | ALU 第二输入 |
| --- | --- |
| `0` | `rs2_data` |
| `1` | `imm` |

### 3.5 `branch_op`（2 位）

| 值 | 含义 |
| --- | --- |
| `2'b00` | 不跳 |
| `2'b01` | beq：`a == b` 时 taken |
| `2'b10` | bne：`a != b` 时 taken |

> `pc_sel` 不在译码器里，它是顶层算出来的：`pc_sel = jump | branch_taken`。

---

## 4. 10 条指令的译码对照（自测用）

| 指令 | opcode | reg_we | mem_we | wb_sel | imm_sel | alu_op | alu_b_sel | branch_op | jump |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| addi | `7'b0010011` | 1 | 0 | 00 | 00 | 000 | 1 | 00 | 0 |
| add | `7'b0110011` | 1 | 0 | 00 | — | 000 | 0 | 00 | 0 |
| sub | `7'b0110011` | 1 | 0 | 00 | — | 001 | 0 | 00 | 0 |
| and | `7'b0110011` | 1 | 0 | 00 | — | 010 | 0 | 00 | 0 |
| or | `7'b0110011` | 1 | 0 | 00 | — | 011 | 0 | 00 | 0 |
| lw | `7'b0000011` | 1 | 0 | 01 | 00 | 000 | 1 | 00 | 0 |
| sw | `7'b0100011` | 0 | 1 | — | 01 | 000 | 1 | 00 | 0 |
| beq | `7'b1100011` | 0 | 0 | — | 10 | — | — | 01 | 0 |
| bne | `7'b1100011` | 0 | 0 | — | 10 | — | — | 10 | 0 |
| jal | `7'b1101111` | 1 | 0 | 10 | 11 | — | — | 00 | 1 |

> add 与 sub 的 opcode 相同，靠 `funct3`（`000` / `000`）和 `funct7`（`0000000` / `0100000`）区分；
> and 是 `funct3 = 111`，or 是 `funct3 = 110`。
> beq 是 `funct3 = 000`，bne 是 `funct3 = 001`。

> **「—」不是「随便接」**：beq / bne / jal 的目标地址由 ALU 算（`cpu_top` 里 A 口选 `pc`、B 口选 `imm`），所以 `decoder` 对这三条必须输出 `alu_op=000`、`alu_b_sel=1`；`alu_b_sel` 输出 0 会算成 `pc+rs2`。

---

## 5. 接口变更流程（不许偷跑）

```
① 群里提需求（说明为什么必须加/改）
        ↓
② 集成评估影响面（要改几个文件、几个人）
        ↓
③ 集成改本文件，版本号 +0.1（v1.0 → v1.1），写变更记录
        ↓
④ 群里 @所有人，宣布"接口已变，今天 24:00 前同步"
        ↓
⑤ 各自改自己的模块，PR 描述里写"已同步 v1.1"
```

## 6. 已知冲突与裁决（2026-12-01 集成裁定）

课程材料之间有 **三处说法不一致**。以下是本仓库采用的版本和理由，**以本文件为准**。
报告/答辩被问到为什么和分工方案不一样，照这里答。

| # | 冲突点 | 材料 A | 材料 B | 本仓库裁决 |
| --- | --- | --- | --- | --- |
| 1 | `wb_sel` 位宽 | 《分工方案》第 7 页：**1 位**（ALU=0 / 内存=1） | 讲义 4.3：必须 **2 位**，否则 `jal` 写不回 `PC+4` | **2 位**：`00`=ALU、`01`=内存、`10`=PC+4 |
| 2 | `alu_ctrl.v` 存废 | 《分工方案》第 4 页：**10 个**模块，含 `alu_ctrl` | 讲义 5.10：建议**删掉**，`decoder` 直接出 3 位 `alu_op` | **删掉**，全仓库 **9 个** RTL 文件 |
| 3 | 复位与写沿 | 《分工方案》第 10 页：低有效、**同步**复位 | 讲义表 9：`rst_n` 低有效**异步**；讲义 5.8 却又写"下降沿写、复位高有效" | **`rst_n` 低有效 + 异步 + `posedge clk` 写**（按表 9） |

**理由：**

1. `jal` 的写回数据是 `PC+4`，它既不是 ALU 结果也不是内存数据，是**第三个来源**。1 位二选一只有两个入口，做不出来，而且往往到第五周才发现。
2. `alu_op` 既然由 `decoder` 直接输出 3 位，`alu_ctrl` 就只剩"一个输入接一个输出"，是空模块；更麻烦的是它会变成"第二个能改运算码的地方"，多人合作时是最典型的打架源。
3. 复位极性全组必须一致，否则有的模块要按 0、有的要按 1，第一次集成必然卡死。异步复位不依赖时钟，仿真里复位更好观测。讲义 5.8 那句"下降沿写、复位高有效"与表 9 直接矛盾，按表 9 执行——表 9 是冻结版。

> 如果组里决定改回《分工方案》的版本，**必须先改本文件、升版本号、全组通知**，不许私下改。

---

## 7. 变更记录

| 版本 | 日期 | 改了什么 | 改的人 |
| --- | --- | --- | --- |
| v1.0 | 2026-12-01 | 初始冻结：9 个模块端口 + 全局时序约定 | 集成 |

> 2026-12-01 文档清理：修正 §2.9「例化 9 个」→ **8 个**，补 §4「—」的安全值说明；**端口表未动**，版本号仍为 v1.0。
````

## `for-ai.md`

````markdown
# for-ai.md —— 给 AI 助手的入口

> 如果你是一个 AI，被要求阅读/分析/修改这个项目，**先读完本文件**，再按需取具体文件。
> 你自己：`https://raw.githubusercontent.com/lwqzmr/riscv-single-cycle-cpu/main/for-ai.md`

## 0. 一句话

中山大学《数字电路实验》期末大作业：用 **Verilog-2001** 从零实现 **32 位 RISC-V 单周期 CPU**，支持 10 条指令，Vivado 行为仿真验收。

## 1. 访问方式（重要）

| 用途 | 用这个 | 不要用 |
| --- | --- | --- |
| 读单个文件 | `https://raw.githubusercontent.com/lwqzmr/riscv-single-cycle-cpu/main/<路径>` | ❌ `github.com/.../blob/...`（430KB HTML，JS 渲染） |
| 列目录 | `https://api.github.com/repos/lwqzmr/riscv-single-cycle-cpu/contents/<目录>?ref=main` | ❌ 网页目录页 |
| 拉整个仓库 | `git clone https://github.com/lwqzmr/riscv-single-cycle-cpu.git` | — |
| **一次读完全部代码** | `https://raw.githubusercontent.com/lwqzmr/riscv-single-cycle-cpu/main/AI_FULL_CODE.md`（90 KB，34 个文件） | — |

仓库是 **public**，以上三种都无需认证。

## 2. 必读的两个文件

| 文件 | 为什么必须先读 |
| --- | --- |
| [`docs/interface.md`](https://raw.githubusercontent.com/lwqzmr/riscv-single-cycle-cpu/main/docs/interface.md) | **端口契约**。9 个模块的端口名/方向/位宽，任何改动都不能违反 |
| [`README.md`](https://raw.githubusercontent.com/lwqzmr/riscv-single-cycle-cpu/main/README.md) | 目录结构、编码约定、协作规矩 |

## 3. 架构（不要重新设计）

9 个 `.v` = 8 个功能模块 + 1 个顶层。

```
pc → imem → decoder → imm_gen ─┐
                     regfile ──┼→ alu → dmem
              branch_unit ─────┘      ↓
                              cpu_top（只做例化与连线）
```

| 模块 | 文件 | 职责 | 时序 |
| --- | --- | --- | --- |
| `pc` | `rtl/pc.v` | 程序计数器 | `posedge` 装载，`rst_n` 低有效**异步**复位 |
| `imem` | `rtl/imem.v` | 64×32 指令 ROM | 组合读 `mem[addr[7:2]]` |
| `decoder` | `rtl/decoder.v` | 主译码，输出 8 个控制信号 | 纯组合 |
| `imm_gen` | `rtl/imm_gen.v` | I/S/B/J 四种立即数 | 纯组合 |
| `regfile` | `rtl/regfile.v` | 32×32 寄存器堆，2 读 1 写 | 写 `posedge`，x0 双保护 |
| `alu` | `rtl/alu.v` | 加/减/与/或 | 纯组合 |
| `branch_unit` | `rtl/branch_unit.v` | beq/bne 条件判断 | 纯组合 |
| `dmem` | `rtl/dmem.v` | 64×32 数据 RAM | 组合读，`posedge clk && mem_we` 写 |
| `cpu_top` | `rtl/cpu_top.v` | 顶层集成 | — |

## 4. 不可违反的约定

1. **10 条指令**：`add` `sub` `and` `or` `addi` `lw` `sw` `beq` `bne` `jal`，覆盖 R/I/S/B/J 五种格式。
2. **单周期**：一个上升沿一条指令。存储器**必须组合读**，加一级时钟就不成立。
3. **容量 64 字 / 256 B**，字节地址取 `addr[7:2]`。不是 1024 字，不是 1 KB。
4. **`wb_sel` 必须是 2 位**：`00`=ALU / `01`=MEM / `10`=PC+4。jal 写回 PC+4 逼出来的。
5. **x0 双保护**：读 `rs==0` 返回 0，写 `rd==0` 丢弃。只做一半会在整机暴露。
6. **分支/跳转目标走 ALU**：`alu_a` 二选一接 `pc`，`alu_b` 接 `imm`，此时 `alu_op` 必须给 `000`、`alu_b_sel` 必须给 `1`。
7. **`pc_sel` 在顶层算**，`decoder` 只输出 `jump` 和 `branch_op`。
8. **复位**：`rst_n` 低有效、**异步**。不是高有效，不是同步。
9. **存储器写**：`posedge clk` 且 `mem_we==1`。**不是下降沿**。
10. **纯 Verilog-2001**：不用 `logic` / `always_comb` / `interface`。

## 5. 怎么跑

需要 Icarus Verilog 或 Vivado。

```bash
# 跑单个 testbench（在仓库根目录）
iverilog -g2001 -o out.vvp rtl/*.v tb/tb_cpu_w4_full.v && vvp out.vvp
```

13 个 testbench（8 单元级 + 5 程序级）在 `tb/`，全部应为 `PASS: 0 error`。

```bash
# Vivado 批量（不需要 .xpr）
vivado -mode batch -source sim/run_sim.tcl -tclargs tb_cpu_w4_full
```

## 6. 测试程序

`prog/` 下 5 组，`.s` 是汇编清单，`.hex` 是机器码（tb 用 `$readmemh` 灌入）。

| 程序 | 覆盖 |
| --- | --- |
| `w2_add_sw` | addi / add / sw 最小闭环，结果 `mem[0]=8` |
| `w3_sum` | bne 循环累加 1..10，结果 x1=55 |
| `w4_all` | and/or/sub/lw/sw |
| `w4_jal` | jal 链接 + 跳过两条指令 |
| `w4_full` | 十条指令全量回归 |

## 7. 当前状态（2026-12-11）

- `main` 分支：**代码全部实现并跑通**，Icarus 与 Vivado 双工具链 13/13 PASS。
- 14 人小组，分工为 **硬件 9 + 软件 4 + 文档 1**，见 [`分工认领表`](https://raw.githubusercontent.com/lwqzmr/riscv-single-cycle-cpu/main/members/README.md)。
- 个人作业在 `members/<编号>-<姓名>/`，**不参与编译**，正式代码在 `rtl/`。
- 已知分支 `hw/08-dmem` 有未合并改动：把 `dmem` 容量改成 1024 字且删了 `initial`，实测会让 2 个整机测试失败。**不要照抄**。

## 8. 规矩（给 AI）

- **不要重新设计架构。** 9 模块、端口契约已冻结，要改先说服人。
- **不要凭空改端口。** 一切以 `docs/interface.md` 为准，冲突时改代码不改契约。
- **不要删 `initial` 初始化块**，否则未写单元是 X，整机测试必挂。
- 改完必须跑通 13 个 tb 再说"完成"。
- 不确定就说不确定，不要编。
````
