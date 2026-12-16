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
