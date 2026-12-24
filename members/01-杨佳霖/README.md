# 01 · 杨佳霖 · 第三轮任务书（5 级流水线探索）

> **第三轮截止时间（DDL）：2026-12-31（下周四）22:00（如有微调以群通知为准）**
> **工作分支**：`hw/01-pc`（动手前请务必先 `git pull` 同步最新的 `pipeline/` 底座）

---

## 一、第二轮工作反馈与待改项

- **肯定与亮点**：第二轮 `jalr/ecall/ebreak/fence` 边界设计完整（奇数地址清零、返回 `PC+4`、`rd=x0`、`ebreak` 停机），判读卡清晰。
- **上轮需修正 / 注意项**：**需修 1 处小问题**：你的 `tb_r2_01_jalr_sys.v` 用 `$readmemh("members/01-杨佳霖/...")` 读含中文路径，在 Windows Icarus 下会静默读空成 `nop`（导致复跑报 8 error，非硬件问题）。**本轮请改用 tb 内编码函数或纯英文路径（如 `prog/`），不要再用含中文的 `$readmemh` 路径！**

---

## 二、第三轮背景（单周期保底 + 5 级流水线进阶）

- **主干单周期 `rtl/`（48 条 RV32IM，19/19 PASS）彻底锁死、一字不改**，保证期末底盘 100% 稳固。
- 集成已基于原有 9 个功能子模块搭通 **5 级顺序流水线底座**（位于独立目录 `pipeline/`，零改动 `rtl/`），**Icarus Verilog (`-Wall`) 与 Vivado 2026.1 双路 PASS**（8 类冒险压测 + 冒泡排序 C 程序 198 拍 PASS）。
- 流水线全部端口与冒险规则已冻结在 **[`pipeline/docs/pipeline_interface.md`](../../pipeline/docs/pipeline_interface.md)**。

---

## 三、你的第三轮任务

- **本轮角色**：段寄存器组 · **`pipe_if_id.v`**（IF/ID 段寄存器）
- **具体验收要点**：
1. 照 `pipeline/docs/pipeline_interface.md` §1.1 独立重写 `pipe_if_id.v`；
2. 必测边界：异步低有效复位、`stall=1` 保持不变、`flush=1` 强清为 `NOP (0x0000_0013)`、以及 **`flush` 优先级高于 `stall`**（两者同为 1 时必须清为 `NOP`）；
3. 顺手修好第二轮 `tb_r2_01_jalr_sys.v` 的中文路径问题并实跑 PASS。

### 本轮需在本目录（`members/01-杨佳霖/`）提交的内容
- **文件清单**：`pipe_if_id.v`、`tb_pipe_if_id.v`、`r3_waveforms/*.png`、`第三轮说明.md`
- **新规提醒（PR 模板已更新）**：本轮请**同时附真实仿真 `PASS: 0 error` 文本输出 + 至少 1 张实际波形截图**（放在 `members/01-杨佳霖/r3_waveforms/`），期末汇报与实验报告直接用！

---

## 四、自测命令与铁律（也给你的 AI 助手看）

```bash
# 在仓库根目录执行：
iverilog -g2001 -Wall -o out.vvp members/01-杨佳霖/pipe_if_id.v members/01-杨佳霖/tb_pipe_if_id.v && vvp out.vvp
```

**给本人和 AI 助手的 4 条铁律**：
1. 动手前先读 `for-ai.md` 和 **`pipeline/docs/pipeline_interface.md`**（v1.0 冻结版）。
2. **只修改自己目录 `members/01-杨佳霖/`**，**严禁改动 `rtl/`、公共 `tb/`、`pipeline/rtl/`、`pipeline/tb/`、`waveforms/` 和其他同学的目录**！
3. 不要在 `$readmemh` 中使用含中文的路径（推荐在 tb 内用编码函数写 `u_imem.mem[]` 或把 `.hex` 放纯英文 `prog/`）。
4. 完成后提交到分支 `hw/01-pc` 并在 GitHub 向 `main` 发起 Pull Request，**DDL：2026-12-31（下周四）22:00（如有微调以群通知为准）**。
