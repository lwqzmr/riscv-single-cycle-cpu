# sim/ — 仿真脚本

## 默认做法：手动跑（推荐新手）

Vivado 里四个动作：

1. 新建 **RTL Project**，器件随便选（仿真不挑器件），一路 Next。
2. **Add Sources**：
   - `rtl/*.v` → **Design Sources**
   - `tb/tb_xxx.v` → **Simulation Sources**
   - **不要勾** `Copy sources into project`，否则会在工程里留副本，和仓库版本对不上。
3. 右键 testbench → **Set as Top**（仿真顶层是 tb，不是 `cpu_top`）。
4. **Flow → Run Simulation → Run Behavioral Simulation**。

改完代码只要点 **Rerun**，不用重建工程。

## 可选：批量跑（集成用）

`run_sim.tcl` 可以在不建工程的情况下，用 Vivado 的 Tcl Console 直接编译+仿真一个 testbench。

```tcl
cd D:/digital_electronics_final_lab/riscv-single-cycle-cpu/sim
source ./run_sim.tcl
```

跑别的 testbench：

```tcl
source ./run_sim.tcl tb_alu
```

命令行批处理（不打开 GUI）：

```powershell
& "C:\AMDDesignTools\2026.1\Vivado\bin\vivado.bat" -mode batch -source run_sim.tcl -tclargs tb_cpu_top
```

> **器件不要改。** 脚本固定 `xc7a35tcpg236-1`（Artix-7 35T），这是 Vivado **免费 WebPACK 授权内含**的器件，正版、2018、只有免费授权的机器都能跑。
> 如果改成实验室板卡上的大器件（例如 `xc7vx485t`，Virtex-7），在免费授权或非正版的机器上会直接报器件不可用。**行为仿真不挑器件，用小器件跑结果一样准。**
> 第一次用请先在 GUI 里手动跑通，再换成批量；批量脚本报错时看 Tcl Console 的**第一条**红字，不要看最后一条。

## 环境与版本

`.v` 是纯 Verilog-2001，和 Vivado 版本无关；`run_sim.tcl` 只用了 2014 年就已存在的核心命令。

| 你的环境 | 行为仿真 | 说明 |
| --- | --- | --- |
| Vivado 2026.1 正版（集成基准环境） | 可以 | 脚本在这里实测通过 |
| Vivado 2018.x | 应该可以 | Tcl 命令都支持，**未实测**；跑不通把第一条红字发群 |
| 只有免费 WebPACK 授权 | 可以 | 脚本用的 `xc7a35t` 在免费范围内 |
| 无器件授权（仅行为仿真） | 可以 | 仿真 `xsim` 不走器件授权检查；综合、生成 bitstream 才受限 |

**注意版本**：`final_lab.xpr` 是 2026.1 建的，2018 打不开；用 2026.1 集成环境可打开 `D:\digital_electronics_final_lab\final_lab\final_lab.xpr`（步骤见 `AI任务书_README改写.md` 路径 A）；版本不匹配时不要打开，也不要传阅仓库外工程。

**Vivado 不在 PATH 怎么办**：命令行调用必须用绝对路径。2026.1 装在 `C:\AMDDesignTools\2026.1\Vivado\bin\vivado.bat`（AMD 收购后改了目录名，**不是** `C:\Xilinx\`）；2018.x 一般在 `C:\Xilinx\Vivado\2018.3\bin\vivado.bat`。

## 回归清单（每周集成日跑一遍）

| # | testbench | 通过标准 |
| --- | --- | --- |
| 1 | `tb_pc` | 复位后 pc=0，每个沿 +4 |
| 2 | `tb_imem` | addr=0 → `00500093`，addr=4 → `00300113` |
| 3 | `tb_decoder` | 10 条指令的控制信号与 `docs/interface.md` 第 4 节一致 |
| 4 | `tb_imm_gen` | I 型 `-1` → `0xFFFFFFFF`；B/J 型偏移已左移 |
| 5 | `tb_regfile` | 写 x5 读回一致；写 x0 仍为 0；双读口不串 |
| 6 | `tb_alu` | 加减与或 + 非法运算码输出 0 |
| 7 | `tb_branch_unit` | beq 相等 taken，bne 不等 taken |
| 8 | `tb_dmem` | `mem_we=0` 时不写 |
| 9 | `tb_cpu_top` | 跑 `prog/w2_add_sw.hex`，`mem[0]=8` |
