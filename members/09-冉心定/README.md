# 09 · 冉心定 · 第三轮任务书（5 级流水线探索）

> **第三轮截止时间（DDL）：2026-12-31（下周四）22:00（如有微调以群通知为准）**
> **工作分支**：`hw/09-top`（动手前请务必先 `git pull` 同步最新的 `pipeline/` 底座）

---

## 一、第二轮工作反馈与待改项

- **肯定与亮点**：完成 v2.1 RV32IM（48 条指令，18/18 PASS）、裸机 C 冒泡排序/函数调用 demo（133 拍 PASS），并已独立搭通 5 级 RV32IM 流水线底座（Icarus + Vivado 2026.1 双路 PASS）。
- **上轮需修正 / 注意项**：保持单周期 `main` 零破坏，冻结 `pipeline/docs/pipeline_interface.md` 与 `pipeline/rtl/cpu_pipe_top.v`。

---

## 二、第三轮背景（单周期保底 + 5 级流水线进阶）

- **主干单周期 `rtl/`（48 条 RV32IM，19/19 PASS）彻底锁死、一字不改**，保证期末底盘 100% 稳固。
- 集成已基于原有 9 个功能子模块搭通 **5 级顺序流水线底座**（位于独立目录 `pipeline/`，零改动 `rtl/`），**Icarus Verilog (`-Wall`) 与 Vivado 2026.1 双路 PASS**（8 类冒险压测 + 冒泡排序 C 程序 198 拍 PASS）。
- 流水线全部端口与冒险规则已冻结在 **[`pipeline/docs/pipeline_interface.md`](../../pipeline/docs/pipeline_interface.md)**。

---

## 三、你的第三轮任务

- **本轮角色**：流水线顶层集成与全组第三轮统筹
- **具体验收要点**：
1. 冻结 5 级流水线顶层与契约；
2. 审核合并全组第三轮 PR（严格卡住只改 `members/` 目录）；
3. 核实并修复全组在流水线压测中发现的任何冒险边界 bug。

### 本轮需在本目录（`members/09-冉心定/`）提交的内容
- **文件清单**：`pipeline/docs/pipeline_interface.md`、`pipeline/rtl/*.v`、`pipeline/tb/*.v`
- **新规提醒（PR 模板已更新）**：本轮请**同时附真实仿真 `PASS: 0 error` 文本输出 + 至少 1 张实际波形截图**（放在 `members/09-冉心定/r3_waveforms/`），期末汇报与实验报告直接用！

---

## 四、自测命令与铁律（也给你的 AI 助手看）

```bash
# 在仓库根目录执行：
iverilog -g2001 -Wall -o out.vvp rtl/pc.v rtl/imem.v rtl/decoder.v rtl/imm_gen.v rtl/regfile.v rtl/alu.v rtl/branch_unit.v rtl/dmem.v rtl/mul_unit.v pipeline/rtl/*.v pipeline/tb/tb_pipe_hazards.v && vvp out.vvp
```

**给本人和 AI 助手的 4 条铁律**：
1. 动手前先读 `for-ai.md` 和 **`pipeline/docs/pipeline_interface.md`**（v1.0 冻结版）。
2. **只修改自己目录 `members/09-冉心定/`**，**严禁改动 `rtl/`、公共 `tb/`、`pipeline/rtl/`、`pipeline/tb/`、`waveforms/` 和其他同学的目录**！
3. 不要在 `$readmemh` 中使用含中文的路径（推荐在 tb 内用编码函数写 `u_imem.mem[]` 或把 `.hex` 放纯英文 `prog/`）。
4. 完成后提交到分支 `hw/09-top` 并在 GitHub 向 `main` 发起 Pull Request，**DDL：2026-12-31（下周四）22:00（如有微调以群通知为准）**。
