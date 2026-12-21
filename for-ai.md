# for-ai.md —— 给 AI 助手的入口（v2.1 完整 RV32IM）

> 如果你是一个 AI，被要求阅读/分析/协助本组任意成员完成任务，**先读完本文件**，再按需读具体文件。
> Raw 入口：`https://raw.githubusercontent.com/lwqzmr/riscv-single-cycle-cpu/main/for-ai.md`

## 0. 一句话

中山大学《数字电路实验》期末大作业（第 5 组，15 人满编）：用 **纯 Verilog-2001** 实现 **32 位单周期 RISC-V CPU**。
**当前已升级至 v2.1 底座：完整支持 RV32IM 全部 48 条指令（40 条 RV32I + 8 条 RV32M，10 个模块，无流水线），Icarus Verilog 与 Vivado 2026.1 双工具链 18/18 PASS。**

## 1. 访问方式

| 用途 | 用这个 | 不要用 |
| --- | --- | --- |
| 读单个文件 | `https://raw.githubusercontent.com/lwqzmr/riscv-single-cycle-cpu/main/<路径>` | ❌ `github.com/.../blob/...` |
| 列目录 | `https://api.github.com/repos/lwqzmr/riscv-single-cycle-cpu/contents/<目录>?ref=main` | ❌ 网页目录页 |
| 拉整个仓库 | `git clone https://github.com/lwqzmr/riscv-single-cycle-cpu.git` | — |
| **一次读完全部代码** | `https://raw.githubusercontent.com/lwqzmr/riscv-single-cycle-cpu/main/AI_FULL_CODE.md` | — |

## 2. 必读文件

1. [`docs/interface.md`](docs/interface.md) —— **v2.0 端口与编码契约（唯一真源）**
2. [`members/<对应成员>/README.md`](members/README.md) —— **该同学第一轮反馈 + 第二轮具体指令包 + DDL（2026-12-21 22:00）**
3. [`README.md`](README.md) —— 仓库总览与协作规范

## 3. v2.0 架构（9 个模块，不要重新设计）

| 模块 | 文件 | v2.0 职责 | 时序 |
| --- | --- | --- | --- |
| `pc` | `rtl/pc.v` | 程序计数器，支持 `halt` 停机保持 | `posedge` 装载，`rst_n` 低有效异步复位 |
| `imem` | `rtl/imem.v` | **256×32（1 KB）** 指令 ROM，越界返回 `nop` | 组合读 `addr[9:2]` |
| `decoder` | `rtl/decoder.v` | **40 条 RV32I** 主译码，输出 11 个控制信号 | 纯组合 |
| `imm_gen` | `rtl/imm_gen.v` | **I / S / B / J / U** 五种立即数（3 位 `imm_sel`） | 纯组合 |
| `regfile` | `rtl/regfile.v` | 32×32 寄存器堆，2 读 1 写，x0 双保护 | 组合读、`posedge` 写 |
| `alu` | `rtl/alu.v` | **10 种 RV32I 运算**（4 位 `alu_op`） | 纯组合 |
| `branch_unit` | `rtl/branch_unit.v` | **6 种分支**（`beq/bne/blt/bge/bltu/bgeu`，3 位 `branch_op`） | 纯组合 |
| `dmem` | `rtl/dmem.v` | **256×32（1 KB）** RAM，支持 `sb/sh/sw` 与 `lb/lh/lw/lbu/lhu` | 组合读、`posedge` 按字节/半字/字写 |
| `cpu_top` | `rtl/cpu_top.v` | 顶层集成（对外观测端口与 v1.0/v2.0 完全兼容） | 含 `alu_a` 三选一、`wdata` 四选一与 `jalr` 最低位清零 |
| `mul_unit` | `rtl/mul_unit.v` | **RV32M 乘除法扩展**（8 条，15 号黄婉彤负责） | 纯组合（`funct7=0000001`, `wb_sel=2'b11`） |

## 4. 不可违反的约定（v2.0）

1. **完整 RV32I 40 条指令**：R(10) + I-ALU(9) + U(2) + Load(5) + Store(3) + Branch(6) + Jump(2) + Fence/System(3)。
2. **单周期**：一个上升沿一条指令，`imem`/`dmem` 必须组合读。
3. **容量 256 字 / 1024 B**，字下标 `addr[9:2]`，保留 `initial` 初始化块。
4. **`wb_sel` 2 位**：`00`=ALU / `01`=MEM / `10`=PC+4。
5. **`alu_a_sel` 2 位**：`00`=rs1 / `01`=pc / `10`=0（`lui` 专用）。
6. **`jump` 2 位**：`00`=不跳 / `01`=`jal` / `10`=`jalr`（`jalr` 跳转目标最低位强制清零）。
7. **x0 双保护**：读 `rs==0` 返回 0，写 `rd==0` 丢弃。
8. **纯 Verilog-2001**：不用 `logic` / `always_comb` / `interface`。

## 5. 怎么跑仿真

```bash
# Icarus Verilog 跑公共测试台（共 16 个：8 单元 + 5 原整机 + 3 新 RV32I 整机）
iverilog -g2001 -o out.vvp rtl/*.v tb/tb_cpu_rv32i_alu_u.v && vvp out.vvp

# Icarus 跑个人第二轮测试台
iverilog -g2001 -o out.vvp rtl/*.v members/<编号>-<姓名>/tb_xxx.v && vvp out.vvp

# Vivado 批量（不需要 .xpr）
vivado -mode batch -source sim/run_sim.tcl -tclargs tb_cpu_rv32i_alu_u
```

## 6. 第二轮给 AI 的硬规矩（DDL：2026-12-21 22:00）

- **只改对应成员的 `members/<编号>-<姓名>/` 目录**，不要擅自改动 `rtl/`、公共 `tb/` 或其他同学目录。
- 本轮重点是帮助该成员针对其认领的 **2–3 条新增指令**写自检整机 tb（直接例化 `cpu_top`）、跑出真实 `PASS: 0 error` 原文，并写出清晰的全通路判读卡（`第二轮说明.md`）。
- 若实测发现主干 `rtl/` 存在 bug，登记到 `docs/issues.md`，不要私自改 `rtl/`。
- 没跑通仿真就如实写“未实跑”，**严禁伪造 PASS 输出**。
