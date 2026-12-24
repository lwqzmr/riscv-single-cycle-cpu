> ⚠️ **【置顶重要提醒 · 动手前必读】**
> 你在**第一轮和第二轮连续两次**都直接修改了主干的 `rtl/dmem.v`、`tb/tb_dmem.v`（以及公共 `waveforms/`），并且没有发 Pull Request！
> 你的代码和实跑截图质量其实很好（第二轮 19/19 PASS 集成已经帮你整理归档进本目录了），但**直接改主干文件会把全组的顶层和公共测试冲乱**。
> **第三轮硬规定：严禁修改 `rtl/`、`tb/`、`pipeline/rtl/`、`pipeline/tb/`、`waveforms/` 里的任何文件！你的所有代码、测试台、波形截图、说明文档，必须且只能放在 `members/08-常博涵/` 目录里，推送到 `hw/08-dmem` 后在 GitHub 点 New Pull Request 提交！**

---

# 08 · 常博涵 · 第三轮任务书（5 级流水线探索）

> **第三轮截止时间（DDL）：2026-12-31（下周四）22:00（如有微调以群通知为准）**
> **工作分支**：`hw/08-dmem`（动手前请务必先 `git pull` 同步最新的 `pipeline/` 底座）

---

## 一、第二轮工作反馈与待改项

- **肯定与亮点**：第二轮独立完成了 256 字小端序 `r2_dmem.v` + `tb_r2_dmem.v`，实测 **19/19 PASS**，而且你附的波形图和终端截图非常真实扎实（集成已帮你归档进 `members/08-常博涵/`）。
- **上轮需修正 / 注意项**：**必须改掉提交习惯**（见顶部置顶红字）：不要再改公共 `rtl/` 和 `tb/`，只放 `members/08-常博涵/` 并提 PR！

---

## 二、第三轮背景（单周期保底 + 5 级流水线进阶）

- **主干单周期 `rtl/`（48 条 RV32IM，19/19 PASS）彻底锁死、一字不改**，保证期末底盘 100% 稳固。
- 集成已基于原有 9 个功能子模块搭通 **5 级顺序流水线底座**（位于独立目录 `pipeline/`，零改动 `rtl/`），**Icarus Verilog (`-Wall`) 与 Vivado 2026.1 双路 PASS**（8 类冒险压测 + 冒泡排序 C 程序 198 拍 PASS）。
- 流水线全部端口与冒险规则已冻结在 **[`pipeline/docs/pipeline_interface.md`](../../pipeline/docs/pipeline_interface.md)**。

---

## 三、你的第三轮任务

- **本轮角色**：流水线专项验证 · **`sw` 写数据前递与访存冒险验证**
- **具体验收要点**：
1. 直接例化流水线顶层 `cpu_pipe_top` 编写 `tb_r3_08_pipe_mem.v`（放 `members/08-常博涵/`）；
2. 必测场景：① `addi x1, x0, 0x5A; sw x1, 0(x0)`（ALU 结果紧跟 `sw` 写数据前递）；② `lw x2, 0(x0); sw x2, 4(x0)`（Load 后紧跟 Store 的 Load-Use 停顿 + 前递）；③ `sb/sh` 后紧跟 `lb/lbu/lh/lhu` 同址读写；
3. 附上实跑 `PASS` 原文 + **至少 1 张波形截图**（放到 `members/08-常博涵/r3_waveforms/`）。

### 本轮需在本目录（`members/08-常博涵/`）提交的内容
- **文件清单**：`tb_r3_08_pipe_mem.v`、`r3_waveforms/*.png`、`第三轮说明.md`
- **新规提醒（PR 模板已更新）**：本轮请**同时附真实仿真 `PASS: 0 error` 文本输出 + 至少 1 张实际波形截图**（放在 `members/08-常博涵/r3_waveforms/`），期末汇报与实验报告直接用！

---

## 四、自测命令与铁律（也给你的 AI 助手看）

```bash
# 在仓库根目录执行：
iverilog -g2001 -Wall -o out.vvp rtl/pc.v rtl/imem.v rtl/decoder.v rtl/imm_gen.v rtl/regfile.v rtl/alu.v rtl/branch_unit.v rtl/dmem.v rtl/mul_unit.v pipeline/rtl/*.v members/08-常博涵/tb_r3_08_pipe_mem.v && vvp out.vvp
```

**给本人和 AI 助手的 4 条铁律**：
1. 动手前先读 `for-ai.md` 和 **`pipeline/docs/pipeline_interface.md`**（v1.0 冻结版）。
2. **只修改自己目录 `members/08-常博涵/`**，**严禁改动 `rtl/`、公共 `tb/`、`pipeline/rtl/`、`pipeline/tb/`、`waveforms/` 和其他同学的目录**！
3. 不要在 `$readmemh` 中使用含中文的路径（推荐在 tb 内用编码函数写 `u_imem.mem[]` 或把 `.hex` 放纯英文 `prog/`）。
4. 完成后提交到分支 `hw/08-dmem` 并在 GitHub 向 `main` 发起 Pull Request，**DDL：2026-12-31（下周四）22:00（如有微调以群通知为准）**。
