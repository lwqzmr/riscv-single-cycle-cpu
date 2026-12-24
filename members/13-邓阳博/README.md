# 13 · 邓阳博 · 第三轮任务书（5 级流水线探索）

> **第三轮截止时间（DDL）：2026-12-31（下周四）22:00（如有微调以群通知为准）**
> **工作分支**：`sw/13-regress`（动手前请务必先 `git pull` 同步最新的 `pipeline/` 底座）

---

## 一、第二轮工作反馈与待改项

- **肯定与亮点**：第二轮 `sra/srai` 全绿，还写了超实用的 **`run_regress.ps1` 一键回归脚本**（Icarus 19/19 PASS）。
- **上轮需修正 / 注意项**：**待补项**：第一/二轮的 **Vivado 双工具链对照表**仍标注待补，如本机 Vivado 装好后请一并补齐。

---

## 二、第三轮背景（单周期保底 + 5 级流水线进阶）

- **主干单周期 `rtl/`（48 条 RV32IM，19/19 PASS）彻底锁死、一字不改**，保证期末底盘 100% 稳固。
- 集成已基于原有 9 个功能子模块搭通 **5 级顺序流水线底座**（位于独立目录 `pipeline/`，零改动 `rtl/`），**Icarus Verilog (`-Wall`) 与 Vivado 2026.1 双路 PASS**（8 类冒险压测 + 冒泡排序 C 程序 198 拍 PASS）。
- 流水线全部端口与冒险规则已冻结在 **[`pipeline/docs/pipeline_interface.md`](../../pipeline/docs/pipeline_interface.md)**。

---

## 三、你的第三轮任务

- **本轮角色**：流水线专项验证 · **单周期 vs 5 级流水线双架构一键回归与性能对比**
- **具体验收要点**：
1. 升级你的 `run_regress.ps1`，一条命令同时跑完单周期 19 个 tb + 流水线全部 tb 并汇总 PASS/FAIL；
2. 对比同一程序（如 `w3_sum`、`c_demo` 冒泡排序）在单周期 vs 5 级流水线下的 **总拍数、停顿拍、冲刷拍、等效 CPI**（参考实测：`c_demo` 单周期 133 拍 CPI=1.00 vs 流水线 198 拍 CPI≈1.49）；
3. 若 Vivado 就绪，加跑一次综合对比单周期与流水线的 **LUT/FF 与最高主频 Fmax**。

### 本轮需在本目录（`members/13-邓阳博/`）提交的内容
- **文件清单**：`run_regress_all.ps1`、`第三轮说明.md`（含对比表与截图）
- **新规提醒（PR 模板已更新）**：本轮请**同时附真实仿真 `PASS: 0 error` 文本输出 + 至少 1 张实际波形截图**（放在 `members/13-邓阳博/r3_waveforms/`），期末汇报与实验报告直接用！

---

## 四、自测命令与铁律（也给你的 AI 助手看）

```bash
# 在仓库根目录执行：
powershell -ExecutionPolicy Bypass -File members/13-邓阳博/run_regress_all.ps1
```

**给本人和 AI 助手的 4 条铁律**：
1. 动手前先读 `for-ai.md` 和 **`pipeline/docs/pipeline_interface.md`**（v1.0 冻结版）。
2. **只修改自己目录 `members/13-邓阳博/`**，**严禁改动 `rtl/`、公共 `tb/`、`pipeline/rtl/`、`pipeline/tb/`、`waveforms/` 和其他同学的目录**！
3. 不要在 `$readmemh` 中使用含中文的路径（推荐在 tb 内用编码函数写 `u_imem.mem[]` 或把 `.hex` 放纯英文 `prog/`）。
4. 完成后提交到分支 `sw/13-regress` 并在 GitHub 向 `main` 发起 Pull Request，**DDL：2026-12-31（下周四）22:00（如有微调以群通知为准）**。
