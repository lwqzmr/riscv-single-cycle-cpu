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

> `cpu_top` 里**几乎没有逻辑**，只有三件事：例化 9 个模块、连线、算两个二选一。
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

## 6. 变更记录

| 版本 | 日期 | 改了什么 | 改的人 |
| --- | --- | --- | --- |
| v1.0 | 2026-12-01 | 初始冻结：9 个模块端口 + 全局时序约定 | 集成 |
