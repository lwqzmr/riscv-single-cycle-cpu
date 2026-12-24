# 12 · 梁铭皓 · 第三轮任务书（5 级流水线探索）

> **第三轮截止时间（DDL）：2026-12-31（下周四）22:00（如有微调以群通知为准）**
> **工作分支**：`sw/12-control`（动手前请务必先 `git pull` 同步最新的 `pipeline/` 底座）

---

## 一、第二轮工作反馈与待改项

- **肯定与亮点**：第二轮 `bltu/bgeu` 非常漂亮，主动把 hex 放到纯英文 `prog/` 避开了中文路径坑，集成代跑一次全 PASS（0 error）！
- **上轮需修正 / 注意项**：第二轮已达标，**无需返工**（以后如果本机装好 Icarus/Vivado 更好，没装可继续提 PR 请集成代跑）。

---

## 二、第三轮背景（单周期保底 + 5 级流水线进阶）

- **主干单周期 `rtl/`（48 条 RV32IM，19/19 PASS）彻底锁死、一字不改**，保证期末底盘 100% 稳固。
- 集成已基于原有 9 个功能子模块搭通 **5 级顺序流水线底座**（位于独立目录 `pipeline/`，零改动 `rtl/`），**Icarus Verilog (`-Wall`) 与 Vivado 2026.1 双路 PASS**（8 类冒险压测 + 冒泡排序 C 程序 198 拍 PASS）。
- 流水线全部端口与冒险规则已冻结在 **[`pipeline/docs/pipeline_interface.md`](../../pipeline/docs/pipeline_interface.md)**。

---

## 三、你的第三轮任务

- **本轮角色**：流水线专项验证 · **循环回跳 + `jal`/`jalr` 连续控制冒险验证**
- **具体验收要点**：
1. 直接例化 `cpu_pipe_top` 编写 `tb_r3_12_pipe_ctrl.v`；
2. 必测场景：① `bne`/`bltu`/`bgeu` 循环（如 1..10 累加得 55），核对 `flush_flag` 触发次数是否精确等于命中跳转次数；② `jal` 调用子程序 + `jalr` 返回（含返回地址 `ra` 立即前递与奇数地址清零）；
3. 附 `PASS` 原文 + 波形截图或参考模型对比。

### 本轮需在本目录（`members/12-梁铭皓/`）提交的内容
- **文件清单**：`tb_r3_12_pipe_ctrl.v`、`r3_waveforms/*.png`、`第三轮说明.md`
- **新规提醒（PR 模板已更新）**：本轮请**同时附真实仿真 `PASS: 0 error` 文本输出 + 至少 1 张实际波形截图**（放在 `members/12-梁铭皓/r3_waveforms/`），期末汇报与实验报告直接用！

---

## 四、自测命令与铁律（也给你的 AI 助手看）

```bash
# 在仓库根目录执行：
iverilog -g2001 -Wall -o out.vvp rtl/pc.v rtl/imem.v rtl/decoder.v rtl/imm_gen.v rtl/regfile.v rtl/alu.v rtl/branch_unit.v rtl/dmem.v rtl/mul_unit.v pipeline/rtl/*.v members/12-梁铭皓/tb_r3_12_pipe_ctrl.v && vvp out.vvp
```

**给本人和 AI 助手的 4 条铁律**：
1. 动手前先读 `for-ai.md` 和 **`pipeline/docs/pipeline_interface.md`**（v1.0 冻结版）。
2. **只修改自己目录 `members/12-梁铭皓/`**，**严禁改动 `rtl/`、公共 `tb/`、`pipeline/rtl/`、`pipeline/tb/`、`waveforms/` 和其他同学的目录**！
3. 不要在 `$readmemh` 中使用含中文的路径（推荐在 tb 内用编码函数写 `u_imem.mem[]` 或把 `.hex` 放纯英文 `prog/`）。
4. 完成后提交到分支 `sw/12-control` 并在 GitHub 向 `main` 发起 Pull Request，**DDL：2026-12-31（下周四）22:00（如有微调以群通知为准）**。
