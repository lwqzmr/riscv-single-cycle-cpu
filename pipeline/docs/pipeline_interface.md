# 5 级流水线接口契约 v1.0（冻结版 · 第三轮）

> **这是第三轮流水线探索的唯一接口宪法。**
> - 主干 `rtl/`（9 个单周期功能子模块 + 单周期 `cpu_top.v`）**一字不改**，保底单周期 19/19 PASS 零风险。
> - 流水线全部代码位于独立目录 `pipeline/rtl/` 与 `pipeline/tb/`，**100% 复用 `rtl/` 全部 9 个功能子模块**（`pc`、`imem`、`decoder`、`imm_gen`、`regfile`、`alu`、`branch_unit`、`dmem`、`mul_unit`）。
> - **修改权限：只有集成（09 冉心定）能改 `pipeline/rtl/` 与本文件。** 组员所有第三轮作业一律放在自己的 `members/<编号>-<姓名>/` 目录内。

- 版本：v1.0（冻结日期：2026-12-24）
- 架构：经典 5 级顺序流水线（`IF → ID → EX → MEM → WB`），支持完整 RV32IM（48 条指令）
- 冒险处理：
  1. **数据冒险**：`EX/MEM → EX` 前递（高优先）+ `MEM/WB → EX` 前递 + `WB → ID` 同拍直通 + **Load-Use 1 拍停顿插气泡**；
  2. **控制冒险**：默认预测不跳转，在 `EX` 级判决分支/跳转，命中时冲刷 `IF/ID` 与 `ID/EX`（2 拍惩罚）；
  3. **停机处理**：`ecall`/`ebreak` 到达 `EX` 级才生效（防止投机停机），冲刷后级并等旧指令走完 `MEM/WB` 后拉高 `halted`。

---

## 1. 新增 7 个流水线模块端口清单（逐字冻结）

### 1.1 `pipe_if_id`（`pipeline/rtl/pipe_if_id.v` · 01 杨佳霖）
```verilog
module pipe_if_id (
    input  wire        clk,
    input  wire        rst_n,
    input  wire        stall,
    input  wire        flush,
    input  wire [31:0] if_pc,
    input  wire [31:0] if_pc_plus4,
    input  wire [31:0] if_instr,
    output reg  [31:0] id_pc,
    output reg  [31:0] id_pc_plus4,
    output reg  [31:0] id_instr
);
```
- 优先级：`!rst_n` > `flush`（输出 `NOP = 32'h0000_0013`）> `!stall`（正常推进）。

### 1.2 `pipe_id_ex`（`pipeline/rtl/pipe_id_ex.v` · 02 段俊俊）
```verilog
module pipe_id_ex (
    input  wire        clk,
    input  wire        rst_n,
    input  wire        flush,
    input  wire [31:0] id_pc,
    input  wire [31:0] id_pc_plus4,
    input  wire [31:0] id_rs1_data,
    input  wire [31:0] id_rs2_data,
    input  wire [31:0] id_imm,
    input  wire [4:0]  id_rs1,
    input  wire [4:0]  id_rs2,
    input  wire [4:0]  id_rd,
    input  wire        id_reg_we,
    input  wire        id_mem_we,
    input  wire [1:0]  id_wb_sel,
    input  wire [3:0]  id_alu_op,
    input  wire [1:0]  id_alu_a_sel,
    input  wire        id_alu_b_sel,
    input  wire [2:0]  id_branch_op,
    input  wire [1:0]  id_jump,
    input  wire [2:0]  id_mem_op,
    input  wire [2:0]  id_mul_op,
    input  wire        id_halt,
    output reg  [31:0] ex_pc,
    output reg  [31:0] ex_pc_plus4,
    output reg  [31:0] ex_rs1_data,
    output reg  [31:0] ex_rs2_data,
    output reg  [31:0] ex_imm,
    output reg  [4:0]  ex_rs1,
    output reg  [4:0]  ex_rs2,
    output reg  [4:0]  ex_rd,
    output reg         ex_reg_we,
    output reg         ex_mem_we,
    output reg  [1:0]  ex_wb_sel,
    output reg  [3:0]  ex_alu_op,
    output reg  [1:0]  ex_alu_a_sel,
    output reg         ex_alu_b_sel,
    output reg  [2:0]  ex_branch_op,
    output reg  [1:0]  ex_jump,
    output reg  [2:0]  ex_mem_op,
    output reg  [2:0]  ex_mul_op,
    output reg         ex_halt
);
```
- `!rst_n || flush` 时所有控制写使能、分支、跳转、停机清零（插入气泡）。

### 1.3 `pipe_ex_mem`（`pipeline/rtl/pipe_ex_mem.v` · 04 李智鹏）
```verilog
module pipe_ex_mem (
    input  wire        clk,
    input  wire        rst_n,
    input  wire [31:0] ex_pc,
    input  wire [31:0] ex_alu_y,
    input  wire [31:0] ex_fwd_val,
    input  wire [31:0] ex_rs2_fwd,
    input  wire [4:0]  ex_rd,
    input  wire        ex_reg_we,
    input  wire        ex_mem_we,
    input  wire [1:0]  ex_wb_sel,
    input  wire [2:0]  ex_mem_op,
    input  wire        ex_halt,
    output reg  [31:0] mem_pc,
    output reg  [31:0] mem_alu_y,
    output reg  [31:0] mem_fwd_val,
    output reg  [31:0] mem_wdata,
    output reg  [4:0]  mem_rd,
    output reg         mem_reg_we,
    output reg         mem_mem_we,
    output reg  [1:0]  mem_wb_sel,
    output reg  [2:0]  mem_mem_op,
    output reg         mem_halt
);
```
- `ex_fwd_val` 在 EX 级统一归并 `alu_y` / `mul_y` / `pc+4`，保证 ALU、RV32M、`jal/jalr` 返回地址全部可从 `EX/MEM` 前递。

### 1.4 `pipe_mem_wb`（`pipeline/rtl/pipe_mem_wb.v` · 05 周祖阳）
```verilog
module pipe_mem_wb (
    input  wire        clk,
    input  wire        rst_n,
    input  wire [31:0] mem_pc,
    input  wire [31:0] mem_fwd_val,
    input  wire [31:0] mem_rdata,
    input  wire [4:0]  mem_rd,
    input  wire        mem_reg_we,
    input  wire [1:0]  mem_wb_sel,
    input  wire        mem_halt,
    output reg  [31:0] wb_pc,
    output reg  [31:0] wb_fwd_val,
    output reg  [31:0] wb_mem_rdata,
    output reg  [4:0]  wb_rd,
    output reg         wb_reg_we,
    output reg  [1:0]  wb_wb_sel,
    output reg         wb_halt
);
```

### 1.5 `forwarding_unit`（`pipeline/rtl/forwarding_unit.v` · 06 甘文伟）
```verilog
module forwarding_unit (
    input  wire [4:0] ex_rs1,
    input  wire [4:0] ex_rs2,
    input  wire       mem_reg_we,
    input  wire [1:0] mem_wb_sel,
    input  wire [4:0] mem_rd,
    input  wire       wb_reg_we,
    input  wire [4:0] wb_rd,
    output reg  [1:0] fwd_a,
    output reg  [1:0] fwd_b
);
```
- 编码：`2'b00` 不前递 / `2'b10` 从 `EX/MEM` 前递（高优先，`mem_rd != 0` 且非 Load）/ `2'b01` 从 `MEM/WB` 前递（`wb_rd != 0`）。

### 1.6 `hazard_unit`（`pipeline/rtl/hazard_unit.v` · 03 刘濮源）
```verilog
module hazard_unit (
    input  wire       ex_is_load,
    input  wire [4:0] ex_rd,
    input  wire [4:0] id_rs1,
    input  wire [4:0] id_rs2,
    input  wire       id_uses_rs1,
    input  wire       id_uses_rs2,
    input  wire       ex_redirect,
    input  wire       ex_halt,
    input  wire       halted_reg,
    output wire       pc_stall,
    output wire       if_id_stall,
    output wire       if_id_flush,
    output wire       id_ex_flush
);
```
- 优先级：跳转/停机冲刷（`ex_redirect || ex_halt || halted_reg`）高于 Load-Use 停顿。

### 1.7 `cpu_pipe_top`（`pipeline/rtl/cpu_pipe_top.v` · 09 冉心定，顶层冻结）
```verilog
module cpu_pipe_top (
    input  wire        clk,
    input  wire        rst_n,
    output wire [31:0] pc,
    output wire [31:0] instr,
    output wire [31:0] alu_y,
    output wire        mem_we,
    output wire [31:0] mem_addr,
    output wire [31:0] mem_wdata,
    output wire [31:0] mem_rdata,
    output wire        halted,
    output wire [31:0] halt_pc,
    output wire        stall_flag,
    output wire        flush_flag
);
```
- 已实测基线：`tb_pipe_hazards`（31 拍，8 类冒险全过）+ `tb_pipe_c_demo`（198 拍，冒泡排序 + `poly(9,7)=66`，有效 CPI≈1.49），Icarus Verilog 与 Vivado 2026.1 双路 PASS。

---

## 2. 编译与仿真命令（仓库根目录执行）

```bash
# Icarus Verilog 跑流水线公共测试台（排除单周期 rtl/cpu_top.v）：
iverilog -g2001 -Wall -o out_pipe.vvp rtl/pc.v rtl/imem.v rtl/decoder.v rtl/imm_gen.v rtl/regfile.v rtl/alu.v rtl/branch_unit.v rtl/dmem.v rtl/mul_unit.v pipeline/rtl/*.v pipeline/tb/tb_pipe_hazards.v
vvp out_pipe.vvp
```
