# 04 · 李智鹏 · 第三轮任务书（5 级流水线探索）

> **第三轮截止时间（DDL）：2026-12-31（下周四）22:00（如有微调以群通知为准）**
> **工作分支**：`hw/04-immgen`（动手前请务必先 `git pull` 同步最新的 `pipeline/` 底座）

---

## 一、第二轮工作反馈与待改项

- **肯定与亮点**：**第二轮标杆！** `xor/xori` 在 Icarus 12 + Vivado 2021.1 双工具链全 PASS，加了 `posedge clk` 探针防空跑，还敏锐指出了文档版本同步细节。
- **上轮需修正 / 注意项**：第二轮已高标准达标，**无需返工**。

---

## 二、第三轮背景（单周期保底 + 5 级流水线进阶）

- **主干单周期 `rtl/`（48 条 RV32IM，19/19 PASS）彻底锁死、一字不改**，保证期末底盘 100% 稳固。
- 集成已基于原有 9 个功能子模块搭通 **5 级顺序流水线底座**（位于独立目录 `pipeline/`，零改动 `rtl/`），**Icarus Verilog (`-Wall`) 与 Vivado 2026.1 双路 PASS**（8 类冒险压测 + 冒泡排序 C 程序 198 拍 PASS）。
- 流水线全部端口与冒险规则已冻结在 **[`pipeline/docs/pipeline_interface.md`](../../pipeline/docs/pipeline_interface.md)**。

---

## 三、你的第三轮任务

- **本轮角色**：段寄存器组 · **`pipe_ex_mem.v`**（EX/MEM 段寄存器）
- **具体验收要点**：
1. 照 `pipeline/docs/pipeline_interface.md` §1.3 独立重写 `pipe_ex_mem.v`；
2. 必测边界：异步复位、连续多拍锁存 `ex_alu_y`/`ex_fwd_val`/`ex_rs2_fwd`/`mem_op`/`halt` 等 10 路信号；并在 `第三轮说明.md` 中讲清为什么需要 `ex_fwd_val` 把 `ALU`/`MUL`/`PC+4` 归并在一起供 `EX/MEM→EX` 前递。

### 本轮需在本目录（`members/04-李智鹏/`）提交的内容
- **文件清单**：`pipe_ex_mem.v`、`tb_pipe_ex_mem.v`、`r3_waveforms/*.png`、`第三轮说明.md`
- **新规提醒（PR 模板已更新）**：本轮请**同时附真实仿真 `PASS: 0 error` 文本输出 + 至少 1 张实际波形截图**（放在 `members/04-李智鹏/r3_waveforms/`），期末汇报与实验报告直接用！

---

## 四、自测命令与铁律（也给你的 AI 助手看）

```bash
# 在仓库根目录执行：
iverilog -g2001 -Wall -o out.vvp members/04-李智鹏/pipe_ex_mem.v members/04-李智鹏/tb_pipe_ex_mem.v && vvp out.vvp
```

**给本人和 AI 助手的 4 条铁律**：
1. 动手前先读 `for-ai.md` 和 **`pipeline/docs/pipeline_interface.md`**（v1.0 冻结版）。
2. **只修改自己目录 `members/04-李智鹏/`**，**严禁改动 `rtl/`、公共 `tb/`、`pipeline/rtl/`、`pipeline/tb/`、`waveforms/` 和其他同学的目录**！
3. 不要在 `$readmemh` 中使用含中文的路径（推荐在 tb 内用编码函数写 `u_imem.mem[]` 或把 `.hex` 放纯英文 `prog/`）。
4. 完成后提交到分支 `hw/04-immgen` 并在 GitHub 向 `main` 发起 Pull Request，**DDL：2026-12-31（下周四）22:00（如有微调以群通知为准）**。
