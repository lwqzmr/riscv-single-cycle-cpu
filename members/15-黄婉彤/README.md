# 15 · 黄婉彤 · 第三轮任务书（5 级流水线探索）

> **第三轮截止时间（DDL）：2026-12-31（下周四）22:00（如有微调以群通知为准）**
> **工作分支**：`hw/15-mul`（动手前请务必先 `git pull` 同步最新的 `pipeline/` 底座）

---

## 一、第二轮工作反馈与待改项

- **肯定与亮点**：刚加入就快速独立写出了全部 8 条 RV32M `mul_unit.v` 与 188 行 `tb_mul_unit.v`，且诚实注明未本地实跑，配合度非常好！
- **上轮需修正 / 注意项**：**⚠️ 第二轮必须修正 2 处问题**（集成代跑实测 20 PASS / 3 FAIL，主干 `rtl/mul_unit.v` 不受影响）：
  1. **`members/15-黄婉彤/mul_unit.v` 有 1 处真 RTL bug**：`mulhsu` (`0x8000_0000 * 2`) 算出了 `0x0000_0001`（应为 `0xFFFF_FFFF`），原因是 Verilog 中有符号与无符号直接相乘会退化为无符号乘法（修复方式见主干 `rtl/mul_unit.v`：把无符号 `b` 高位补 32 个 0 扩成 64 位再 `$signed(ub)`）；
  2. **`members/15-黄婉彤/tb_mul_unit.v` 有 3 处期望值写错**：`mulhsu(0x8000_0000, 2)` 应期望 `0xFFFF_FFFF`（原写 `0xC000_0000`）；`rem(-20, 6)` 应期望 `0xFFFF_FFFE`（`-2`，原写 `-6`）；`remu(0xFFFF_FFF0, 6)` 应期望 `0x0000_0000`（原写 `4`）。**你的 `rem`/`remu` 硬件其实是对的，改完期望值就绿！**

---

## 二、第三轮背景（单周期保底 + 5 级流水线进阶）

- **主干单周期 `rtl/`（48 条 RV32IM，19/19 PASS）彻底锁死、一字不改**，保证期末底盘 100% 稳固。
- 集成已基于原有 9 个功能子模块搭通 **5 级顺序流水线底座**（位于独立目录 `pipeline/`，零改动 `rtl/`），**Icarus Verilog (`-Wall`) 与 Vivado 2026.1 双路 PASS**（8 类冒险压测 + 冒泡排序 C 程序 198 拍 PASS）。
- 流水线全部端口与冒险规则已冻结在 **[`pipeline/docs/pipeline_interface.md`](../../pipeline/docs/pipeline_interface.md)**。

---

## 三、你的第三轮任务

- **本轮角色**：修好上轮 `mul_unit` + **RV32M 在 5 级流水线中的数据前递验证**
- **具体验收要点**：
1. 先修好 `members/15-黄婉彤/mul_unit.v` 的 `mulhsu` bug 与 `tb_mul_unit.v` 的 3 处期望值，确认 `tb_mul_unit` 23/23 全 PASS；
2. 直接例化 `cpu_pipe_top` 编写 `tb_r3_15_pipe_rv32m.v`，测试 `mul → div → rem` 背靠背 RAW 前递、`lw → mul` Load-Use 停顿，以及 `div` 除 0 与溢出边界在流水线中的正确性；
3. 附 `PASS` 原文（如本机无环境可提 PR 请集成代跑）与波形截图。

### 本轮需在本目录（`members/15-黄婉彤/`）提交的内容
- **文件清单**：修正后的 `mul_unit.v`/`tb_mul_unit.v` + `tb_r3_15_pipe_rv32m.v`、`r3_waveforms/*.png`、`第三轮说明.md`
- **新规提醒（PR 模板已更新）**：本轮请**同时附真实仿真 `PASS: 0 error` 文本输出 + 至少 1 张实际波形截图**（放在 `members/15-黄婉彤/r3_waveforms/`），期末汇报与实验报告直接用！

---

## 四、自测命令与铁律（也给你的 AI 助手看）

```bash
# 在仓库根目录执行：
iverilog -g2001 -Wall -o out.vvp members/15-黄婉彤/mul_unit.v members/15-黄婉彤/tb_mul_unit.v && vvp out.vvp
```

**给本人和 AI 助手的 4 条铁律**：
1. 动手前先读 `for-ai.md` 和 **`pipeline/docs/pipeline_interface.md`**（v1.0 冻结版）。
2. **只修改自己目录 `members/15-黄婉彤/`**，**严禁改动 `rtl/`、公共 `tb/`、`pipeline/rtl/`、`pipeline/tb/`、`waveforms/` 和其他同学的目录**！
3. 不要在 `$readmemh` 中使用含中文的路径（推荐在 tb 内用编码函数写 `u_imem.mem[]` 或把 `.hex` 放纯英文 `prog/`）。
4. 完成后提交到分支 `hw/15-mul` 并在 GitHub 向 `main` 发起 Pull Request，**DDL：2026-12-31（下周四）22:00（如有微调以群通知为准）**。
