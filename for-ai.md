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
