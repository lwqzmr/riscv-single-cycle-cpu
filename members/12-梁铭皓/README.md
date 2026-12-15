# 12 · 梁铭皓 · 软件 · 控制流

本周**不写硬件代码**，任务是把这条通路讲清楚：程序跑过去，每一拍发生了什么。

## 本周交这两样

| 文件 | 放什么 |
| --- | --- |
| `判读记录.md` | 用 `w3_sum、w4_jal`，逐拍记：这一拍 PC 是多少、指令是什么、关键信号是什么、结果对不对 |
| 可选：自己的程序 | 想补边界用例就自己写 `.s` 和 `.hex` 放这里，命名 `12_xxx.hex` |

判读要覆盖：**beq / bne 命中与不命中两条路径、jal 的链接地址与跳转目标**。

## 怎么跑

图形界面最直观：双击 `report/vivado/riscv_cpu.xpr` → Run Simulation → 选对应的 tb。

或者命令行，在仓库根目录：

```
vivado -mode batch -source sim/run_sim.tcl -tclargs tb_cpu_w4_full
```

波形用 `python tools/vcd_wave.py` 出图，或者直接看 VCD。

## 规矩

- 只改自己这个目录，不要动 `rtl/`、`tb/`、`prog/` 里的公共文件。
- 发现问题写进 `docs/issues.md`，不要自己改别人的模块。

---

## 完成情况（2026-12-14）

| 文件 | 状态 |
| --- | --- |
| `判读记录.md` | 已完成：W3/W4 逐拍表 + 自写 `12_ctrl_flow` 四条控制流路径判读 |
| `12_ctrl_flow.s` / `12_ctrl_flow.hex` | 已完成：覆盖 beq/bne 命中与不命中、jal 链接/目标、jal rd=x0 |
| `tb_12_ctrl_flow.v` | 已写好（自检查 + VCD），待在有 Icarus/Vivado 的机器上实跑 |
| `12_ctrl_flow_check.py` / `12_ctrl_flow_trace.txt` | 已实跑，参考模型自检 `PASS: 0 error` |

说明：本目录中没有改动 `rtl/` / `tb/` / `prog/` 的公共文件。
逐拍数据按 `rtl/` 真值表推演，并与 `docs/verification.md` 中已有 13/13 tb PASS 的终值交叉核对；
本次工作环境未安装 Icarus / Vivado，所以新 tb 的 VCD 未在本机生成。
