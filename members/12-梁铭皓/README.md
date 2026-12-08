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
