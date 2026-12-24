# 06 · 甘文伟 · 第三轮任务书（5 级流水线探索）

> **第三轮截止时间（DDL）：2026-12-31（下周四）22:00（如有微调以群通知为准）**
> **工作分支**：`hw/06-alu`（动手前请务必先 `git pull` 同步最新的 `pipeline/` 底座）

---

## 一、第二轮工作反馈与待改项

- **肯定与亮点**：第二轮 `srl/srli` 在 Vivado 2018.3 实跑 25 项 PASS，还专门与 `sra`/`srai` 做了同输入对照，质量很高。
- **上轮需修正 / 注意项**：第二轮已达标，**无需返工**（以后开新任务前记得先 `git pull origin main` 保持分支最新）。

---

## 二、第三轮背景（单周期保底 + 5 级流水线进阶）

- **主干单周期 `rtl/`（48 条 RV32IM，19/19 PASS）彻底锁死、一字不改**，保证期末底盘 100% 稳固。
- 集成已基于原有 9 个功能子模块搭通 **5 级顺序流水线底座**（位于独立目录 `pipeline/`，零改动 `rtl/`），**Icarus Verilog (`-Wall`) 与 Vivado 2026.1 双路 PASS**（8 类冒险压测 + 冒泡排序 C 程序 198 拍 PASS）。
- 流水线全部端口与冒险规则已冻结在 **[`pipeline/docs/pipeline_interface.md`](../../pipeline/docs/pipeline_interface.md)**。

---

## 三、你的第三轮任务

- **本轮角色**：冒险核心组 · **`forwarding_unit.v`**（EX 级数据前递控制）
- **具体验收要点**：
1. 照 `pipeline/docs/pipeline_interface.md` §1.5 独立重写 `forwarding_unit.v`；
2. 必测边界：`EX/MEM→EX` (`2'b10`)、`MEM/WB→EX` (`2'b01`)、**双命中时 `EX/MEM` 优先于 `MEM/WB`**、`rd == x0` 禁止前递、`mem_wb_sel == 2'b01`（Load 尚未读出）禁止从 `EX/MEM` 前递。

### 本轮需在本目录（`members/06-甘文伟/`）提交的内容
- **文件清单**：`forwarding_unit.v`、`tb_forwarding_unit.v`、`r3_waveforms/*.png`、`第三轮说明.md`
- **新规提醒（PR 模板已更新）**：本轮请**同时附真实仿真 `PASS: 0 error` 文本输出 + 至少 1 张实际波形截图**（放在 `members/06-甘文伟/r3_waveforms/`），期末汇报与实验报告直接用！

---

## 四、自测命令与铁律（也给你的 AI 助手看）

```bash
# 在仓库根目录执行：
iverilog -g2001 -Wall -o out.vvp members/06-甘文伟/forwarding_unit.v members/06-甘文伟/tb_forwarding_unit.v && vvp out.vvp
```

**给本人和 AI 助手的 4 条铁律**：
1. 动手前先读 `for-ai.md` 和 **`pipeline/docs/pipeline_interface.md`**（v1.0 冻结版）。
2. **只修改自己目录 `members/06-甘文伟/`**，**严禁改动 `rtl/`、公共 `tb/`、`pipeline/rtl/`、`pipeline/tb/`、`waveforms/` 和其他同学的目录**！
3. 不要在 `$readmemh` 中使用含中文的路径（推荐在 tb 内用编码函数写 `u_imem.mem[]` 或把 `.hex` 放纯英文 `prog/`）。
4. 完成后提交到分支 `hw/06-alu` 并在 GitHub 向 `main` 发起 Pull Request，**DDL：2026-12-31（下周四）22:00（如有微调以群通知为准）**。
