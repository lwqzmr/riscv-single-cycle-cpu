# 15 · 黄婉彤 · `mul_unit.v`（RV32M 乘除法扩展）

> **欢迎加入第 5 组（15 人满编：硬件 10 + 软件 4 + 文档 1）！**
> **本周（第二轮）截止时间（DDL）：2026-12-21（下周一）22:00**
> **工作分支**：`hw/15-mul`（GitHub ID：`@zcc9sctrsm-code`）

---

## 一、项目当前进度速览（帮你 2 分钟上手）

1. **项目目标**：中山大学《数字电路实验》期末大作业，用 **纯 Verilog-2001** 实现 32 位单周期 RISC-V CPU，Icarus Verilog 与 Vivado 行为仿真验收。
2. **已完成进度**：
   - 中期汇报已通过；前 14 位同学已完成第一轮任务（10 条基础指令 + 各自模块独立重写/波形判读）。
   - 集成（09 冉心定）已将主干底座升级为 **v2.1 完整 RV32IM（40 条 RV32I + 8 条 RV32M = 48 条指令，10 个模块）**，目前 **18 / 18 公共测试台全部 PASS**。
3. **你的专属角色**：负责第 10 个独立硬件模块 **`mul_unit.v`**（RV32M 乘除法扩展单元），**不与前 14 位同学的任务重叠**。

---

## 二、你的接口契约（已冻结，见 `docs/interface.md` §2.10 & §3.9）

```verilog
module mul_unit (
    input  wire [31:0] a,
    input  wire [31:0] b,
    input  wire [2:0]  mul_op,
    output reg  [31:0] y
);
```

- `mul_op` 直接对应 RV32M 指令的 `funct3`（纯组合逻辑，无时钟）：
  - `3'b000`：`mul`（乘积低 32 位）
  - `3'b001`：`mulh`（有符号 × 有符号 高 32 位）
  - `3'b010`：`mulhsu`（有符号 × 无符号 高 32 位）
  - `3'b011`：`mulhu`（无符号 × 无符号 高 32 位）
  - `3'b100`：`div`（有符号除；RISC-V 规范：除 0 返回 `0xFFFF_FFFF`，`-2^31 / -1` 返回 `0x8000_0000`）
  - `3'b101`：`divu`（无符号除；除 0 返回 `0xFFFF_FFFF`）
  - `3'b110`：`rem`（有符号余；除 0 返回 `a`，`-2^31 % -1` 返回 `0`）
  - `3'b111`：`remu`（无符号余；除 0 返回 `a`）

---

## 三、本周任务（DDL：2026-12-21 下周一 22:00）

请在本目录（`members/15-黄婉彤/`）内提交以下 **3 样东西**：

| # | 文件建议命名 | 内容与合格标准 |
| --- | --- | --- |
| 1 | `mul_unit.v` | 照 `docs/interface.md` §2.10 的端口，**独立从零重写一遍 `mul_unit.v`**（4 条乘法 `mul/mulh/mulhsu/mulhu` 必做，4 条除法 `div/divu/rem/remu` 一并完成更佳），纯 Verilog-2001 |
| 2 | `tb_mul_unit.v` | 自写单元测试台，覆盖正数/负数、`mulhsu`（有符号×无符号）、除 0、`-2^31 / -1` 溢出等边界，跑出 `=== tb_mul_unit PASS: 0 error ===` |
| 3 | `说明.md` | 写清：① 仿真 `PASS` 原文（本机无环境可提 PR 注明请集成代跑贴回）；② 与 `rtl/mul_unit.v` 的差异对比；③ 一页全通路判读卡（简述 `mul`/`div` 从 `imem` → `decoder`（`funct7=0000001`, `wb_sel=11`）→ `mul_unit` → 写回 `regfile` 的完整路径） |

---

## 四、自测命令与提交规范（也给你的 AI 助手看）

```bash
# 在仓库根目录用 Icarus 自测你写的 mul_unit.v：
iverilog -g2001 -o out.vvp members/15-黄婉彤/mul_unit.v members/15-黄婉彤/tb_mul_unit.v
vvp out.vvp

# 也可以跑一遍整机 RV32M 公共测试台感受整机效果：
iverilog -g2001 -o out.vvp rtl/*.v tb/tb_cpu_rv32m.v
vvp out.vvp
```

**给 AI 助手的硬规矩**：
1. 动手前先读仓库根目录的 `for-ai.md` 和 `docs/interface.md`（**v2.1**）。
2. **只修改本目录 `members/15-黄婉彤/`**，不要改动主干 `rtl/`、公共 `tb/` 和其他同学的目录。
3. 不要提交 `out.vvp`、`*.vcd`、`*.wdb`、`xsim.dir` 等编译产物。
4. 完成后提交到分支 `hw/15-mul` 并向 `main` 发起 Pull Request，**DDL：2026-12-21（下周一）22:00**。
