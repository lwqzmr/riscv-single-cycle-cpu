# 验证报告 —— 10 条指令单周期 CPU

- 版本：v1.0（2026-12-01）
- 范围：`rtl/` 9 个模块、`tb/` 13 个 testbench、`prog/` 5 组测试程序
- 编写：员工四（AI 辅助）
- 原则：**只写实际跑过、留下日志的结果**。没验证的内容统一放在第 9 节，不当结论用。

## 0. 结论

| 项目 | 结果 |
| --- | --- |
| RTL 模块 | 9/9 实现完毕（8 个子模块 + `cpu_top`） |
| 端口与契约 | 9/9 与 `docs/interface.md` v1.0 **逐字一致**，0 处差异 |
| Icarus Verilog 14.0 | 13/13 testbench PASS，`-g2001 -Wall` 零警告 |
| Vivado 2026.1 xsim | 13/13 testbench PASS |
| 指令覆盖 | 10/10 条都在程序级测试里执行并检查到结果 |
| 波形 | 3 张关键时序图，已人工目检 |

一句话：**代码层面全流程已经闭环**；组织层面的事（组会追认、助教确认、评分口径）不在本报告能力范围内，见第 9 节。

## 1. 验证环境

| 工具 | 版本 | 用途 |
| --- | --- | --- |
| Icarus Verilog | 14.0（`C:\iverilog\bin`） | 日常回归、生成 VCD |
| vvp | 14.0 | 跑 Icarus 编译产物 |
| Vivado Simulator（xsim） | 2026.1 | 教学验收口径的交叉验证 |
| PowerShell | 7.6.4 | 批量跑 tb、端口校验、VCD 转图 |
| Chrome headless | 当前稳定版 | SVG 转 PNG（仅画图用） |

两套仿真器的意义：Icarus 跑得快，适合每次改完就回归；Vivado 是任务书指定的验收工具。**两套都过**，说明结果不是靠某一个仿真器的宽松语义混过去的。

## 2. 被测对象

| 模块 | 行数 | 职责 | 关键实现 |
| --- | --- | --- | --- |
| `pc.v` | 28 | 程序计数器 | `rst_n` 低有效**异步**复位；`posedge clk` 装 `pc_next` |
| `imem.v` | 35 | 64×32 指令 ROM | 组合读 `mem[addr[7:2]]`；上电预填 nop；程序由 tb 层次灌入 |
| `dmem.v` | 41 | 64×32 数据 RAM | 组合读；`posedge clk && mem_we` 写 |
| `regfile.v` | 45 | 32×32 寄存器堆 | 两路组合读；`posedge` 写；x0 写入丢弃 + 读出恒 0 双保护 |
| `alu.v` | 30 | 加减与或 | `000/001/010/011`；其余 op 输出 0 |
| `imm_gen.v` | 35 | I/S/B/J 立即数 | 四条位切片，逐字取自 `docs/research_notes.md` 表 2 |
| `decoder.v` | 139 | 指令译码 | 默认安全值 + `case` 覆盖 10 条；`funct7` 区分 add/sub，`funct3` 区分 and/or/beq/bne |
| `branch_unit.v` | 28 | 分支条件 | `00` 不跳 / `01` beq / `10` bne / `11` 非法不跳 |
| `cpu_top.v` | 144 | 顶层接线 | 分支与跳转目标复用 ALU（`alu_a` 二选一接 `pc`）；`pc_sel = jump \| branch_taken` |

合计 525 行，全部 **Verilog-2001**（无 SystemVerilog 语法）。时序逻辑统一 `<=`，组合逻辑统一 `=`，每个 `case` 都有 `default`。

## 3. 接口契约一致性

**方法**：脚本读取 `docs/interface.md` 里 9 个 ```verilog 代码块，抽取 `module` 端口声明；再读 `rtl/*.v` 的实际模块头；两边做空白归一化后逐字比对。

**结果**：

```
OK: alu 端口逐字一致
OK: branch_unit 端口逐字一致
OK: cpu_top 端口逐字一致
OK: decoder 端口逐字一致
OK: dmem 端口逐字一致
OK: imem 端口逐字一致
OK: imm_gen 端口逐字一致
OK: pc 端口逐字一致
OK: regfile 端口逐字一致
---- 9 modules checked, 0 diff ----
```

原始输出：`waveforms/port_check.txt`（项目工作区，不入库）。

说明：`docs/interface.md` 本次**没有修改**。工作树里它的 `M` 状态是上一轮文档整理留下的，不属于本次改动，也没有被提交。

## 4. 单元级测试（8 个）

| testbench | 激励 / 覆盖 | 结果 |
| --- | --- | --- |
| `tb_pc.v` | 复位 `pc=0`；每沿装 `pc_next`（0→4→8→C，含跳变值 0x100）；复位中途拉低立即回 0 | PASS |
| `tb_imem.v` | `addr=0x00/0x04/0x08/0x0C/0x10` 读 W2 五条机器码；`0x11` 与 `0x10` 同字（验证 `addr[7:2]`）；未加载区读出 nop | PASS |
| `tb_dmem.v` | 写后读；`mem_we=0` 不写；同址覆盖；地址按字对齐 | PASS |
| `tb_regfile.v` | 双读口同时读；写 x0 被丢弃；x0 读出恒 0 | PASS |
| `tb_alu.v` | 加/减/与/或；`0xFFFFFFFF+1` 回绕；`1-2=-1`；非法 `alu_op=111` 输出 0 | PASS |
| `tb_branch_unit.v` | `00/01/10/11` 四态 × 相等/不等 两种输入 | PASS |
| `tb_imm_gen.v` | `research_notes` 表 2.2 的 15 条真实机器码回代，覆盖 I/S/B/J 与负数符号扩展 | PASS |
| `tb_decoder.v` | 10 条指令 + 非法指令 + 非法 `funct7`，逐个核对 8 个控制信号 | PASS |

每个 tb 都以 `=== tb_xxx PASS: 0 error ===` 收尾。

## 5. 程序级测试（5 个）

| testbench | 程序 | 覆盖 | 关键期望 | 结果 |
| --- | --- | --- | --- | --- |
| `tb_cpu_top.v` | `prog/w2_add_sw.hex` | addi×2、add、sw、nop | x1=5、x2=3、x3=8、mem[0]=8、x0=0；pc 前 8 拍严格 +4 | PASS |
| `tb_cpu_w3_sum.v` | `prog/w3_sum.hex` | addi、add、bne 循环 | x1=55、mem[0]=55；`0x0C` 命中 10 次 | PASS |
| `tb_cpu_w4_all.v` | `prog/w4_all.hex` | and、or、sub、lw、sw | x3=3、x4=15、x5=12、x6=3、x7=15；mem[0..3]=3/15/12/3 | PASS |
| `tb_cpu_w4_jal.v` | `prog/w4_jal.hex` | jal 链接 + 跳过两条 sw | x2=0x08（链接地址）、x4=4、x6=0；mem[2]=mem[3]=0、mem[4]=4 | PASS |
| `tb_cpu_w4_full.v` | `prog/w4_full.hex` | 10 条指令全量回归（30 条指令） | 14 个寄存器 + 7 个内存字逐项核对 | PASS |

`w4_full` 的期望值：

- 寄存器：x1=3、x2=15、x3=3、x4=15、x5=12、x6=18、x7=3、x8=18、x9=1、x10=10、x11=0x54、x12=0、x13=13、x14=0、x0=0
- 内存：mem[0..6] = 3、15、12、18、0、13、0x54

### 指令覆盖矩阵

| 指令 | 单元级 | 程序级 |
| --- | --- | --- |
| addi | `tb_imm_gen` / `tb_decoder` | 全部 5 个 |
| add | `tb_alu` / `tb_decoder` | w2、w3、w4_full |
| sub | `tb_alu` / `tb_decoder` | w4_all、w4_full |
| and | `tb_alu` / `tb_decoder` | w4_all、w4_full |
| or | `tb_alu` / `tb_decoder` | w4_all、w4_full |
| lw | `tb_decoder` / `tb_imem` | w4_all、w4_full |
| sw | `tb_decoder` / `tb_dmem` | 全部 5 个 |
| beq | `tb_branch_unit` / `tb_decoder` | w4_full |
| bne | `tb_branch_unit` / `tb_decoder` | w3、w4_full |
| jal | `tb_decoder` / `tb_imm_gen` | w4_jal、w4_full |

## 6. 双仿真器交叉验证

### 6.1 Icarus Verilog

- 13/13 PASS，0 failing
- 编译参数 `-g2001 -Wall`，无 warning、无 sorry
- 原始日志：`waveforms/regression_iverilog.txt`

### 6.2 Vivado 2026.1 xsim

- 13/13 PASS，0 failing
- 原始日志：`waveforms/regression_xsim.txt`
- `sim/run_sim.tcl` 已重写，原因：2026.1 对 `create_project -in_memory` 建的工程直接报
  `ERROR: [Common 17-53] User Exception: The current project is in-memory. Please use Save Project As ...`，
  原脚本 `launch_simulation` 根本跑不起来。

重写后的流程是 `xvlog --nolog` → `xelab --debug typical <top> -s <top>_snap --nolog` → `xsim <top>_snap --R --nolog --wdb <top>.wdb`：

- 不建 `.xpr`、不产生工程目录，任何 Vivado 版本都能跑；
- 工作目录固定在仓库根，tb 里的 `prog/*.hex` 相对路径才读得到；
- 跑完删除 `xsim.dir`，只留一个 `*.wdb`（已被 `.gitignore` 挡住）；
- **xsim 的退出码不反映 tb 里的 FAIL**，脚本用文本 `=== <top> PASS: 0 error ===` 判定成败。

### 6.3 干净检出复跑

为确认提交内容本身是自包含的（没有漏提交 `prog/*.hex` 或依赖工作区临时文件），从 `integ/w4` 分支用 `git worktree add` 拉了一份干净副本重跑：

```
clean worktree: 13/13 PASS
```

这份副本里只有仓库内的文件，没有再引用工作区里的任何临时脚本。

## 7. 波形证据

图片在 `docs/waveforms/`，都是 tb 的 VCD 转出来的，红色虚线是关键时间光标。

### 7.1 W2：addi / addi / add / sw

![W2 波形](waveforms/w2_top_add_sw_mem0_eq_8.png)

看图顺序（0–180 ns，时钟 10 ns）：

1. `rst_n` 前 100 ns 为低，`pc` 保持 0；100 ns 释放后 `pc` 依次 0→4→8→C→10。
2. `instr` 依次 `00500093`（addi x1,x0,5）→ `00300113`（addi x2,x0,3）→ `002081B3`（add x3,x1,x2）→ `00302023`（sw x3,0(x0)）→ `00000013`（nop）。
3. 光标 135 ns：`mem_we=1`、`mem_addr=0`、`mem_wdata=8`，这是 sw 在时钟沿写内存；140 ns 后 `mem_rdata` 变 8。
4. `reg_we` 在 sw 拍为低，其余为高（nop 写 x0 被丢弃）。

### 7.2 W3：bne 循环求和 1..10

![W3 波形](waveforms/w3_top_bne_loop_55.png)

光标 145 ns 处 `pc` 从 `0x14` 回跳到 `0x0C`，`instr` 从 `FE311CE3`（bne x2,x1,-8）切回 `002080B3`（add）——这就是循环体重复执行的位置。程序跑完 x1=55、mem[0]=55。

### 7.3 W4：jal 链接与跳转

![W4 jal 波形](waveforms/w4_top_jal_link.png)

光标 115 ns 处 `pc` 从 `0x04` 跳到 `0x18`，`instr` 从 `0140016F`（jal x2,+20）切到 `00400213`（addi x4,x0,4）。同一拍 `wb_sel=2`（写回 PC+4），所以 x2 得到链接地址 `0x08`；被跳过的两条 sw 没有产生 `mem_we`，mem[2]、mem[3] 保持 0。

## 8. 复现步骤

以下命令都在 `D:\digital_electronics_final_lab\riscv-single-cycle-cpu` 下执行。

### 8.1 Icarus 跑单个 tb

```powershell
cd D:\digital_electronics_final_lab\riscv-single-cycle-cpu
$rtl = (Get-ChildItem rtl\*.v).FullName
& C:\iverilog\bin\iverilog.exe -g2001 -Wall -o "$env:TEMP\tb_cpu_top.out" $rtl tb\tb_cpu_top.v
& C:\iverilog\bin\vvp.exe "$env:TEMP\tb_cpu_top.out"
```

> 注意：PowerShell 下 iverilog **不会自己展开通配符**，必须像上面这样把文件列表展开后传进去。

### 8.2 Icarus 跑全部 13 个

```powershell
$rtl = (Get-ChildItem rtl\*.v).FullName
$tbs = 'tb_pc','tb_imem','tb_dmem','tb_regfile','tb_alu','tb_branch_unit',
       'tb_imm_gen','tb_decoder','tb_cpu_top','tb_cpu_w3_sum',
       'tb_cpu_w4_all','tb_cpu_w4_jal','tb_cpu_w4_full'
foreach ($t in $tbs) {
    & C:\iverilog\bin\iverilog.exe -g2001 -Wall -o "$env:TEMP\$t.out" $rtl "tb\$t.v"
    & C:\iverilog\bin\vvp.exe "$env:TEMP\$t.out" | Select-String 'PASS|FAIL'
}
```

### 8.3 Vivado 跑单个 tb

命令行：

```powershell
& "C:\AMDDesignTools\2026.1\Vivado\bin\vivado.bat" -mode batch `
  -source sim\run_sim.tcl -tclargs tb_cpu_w4_full
```

或在 Vivado 的 Tcl Console：

```tcl
cd D:/digital_electronics_final_lab/riscv-single-cycle-cpu/sim
source ./run_sim.tcl tb_cpu_w4_full
```

### 8.4 图形界面（双击 .xpr）

工程文件：

```
D:\digital_electronics_final_lab\riscv_cpu_vivado\riscv_cpu.xpr
```

里面已经加好 9 个 RTL、13 个 testbench，默认仿真顶层是 `tb_cpu_w4_full`。打开后直接点
`Run Simulation → Run Behavioral Simulation` 就能跑。

换一个 testbench：在 Sources 窗口展开 `Simulation Sources → sim_1`，右键 `tb_xxx.v` → `Set as Top`，再跑一次。

**注意**：工程属性 `XSIM.COMPILE.TCL.PRE` 指向 `sim/vivado_gui_prep.tcl`。这个脚本会把 `prog/*.hex`
复制到 xsim 的工作目录；没有它，tb 里的相对路径 `prog/xxx.hex` 读不到，波形会全场 0，
看起来像 CPU 没工作。仓库里旧的 `final_lab\final_lab.xpr` 没有这个处理，且只加了 W2 一个 tb，不要用它验收。

### 8.5 看波形

Vivado：`File > Open Waveform`，选仓库根目录下的 `tb_xxx.wdb`；或者在图形仿真跑完后直接在 Waveform 窗口看。

Icarus：tb 会在仓库根目录生成 `tb_xxx.vcd`，用 GTKWave 打开；`*.vcd` 已被 `.gitignore` 挡住，不会误提交。

## 9. 已知限制与设计选择

以下不是代码 bug，但验收时可能被问，报告中应如实写清楚：

1. **W4 第四个地址是本实现新增的定义**。任务书的 W4 表格只给到第三个地址，`prog/w4_all.s` 把 sub 的结果存到 `0x0C`（mem[3]=3），目的是让 sub 也有一次内存回读。
2. **jal 被归入 W4**（`w4_jal` / `w4_full`），不是 W2。如果任务书要求 W2 就包含 jal，只需在 `tb_cpu_top.v` 的期望表里补一条，不动 RTL。
3. **分支/跳转目标走 ALU** 是 `docs/interface.md` 的既定接法（`alu_a` 二选一接 `pc`），属于实现选择。若改成独立加法器，只改 `cpu_top.v`，子模块端口不变。
4. **程序跑完没有 halt**。PC 会继续取 nop，直到 `0x100` 后因 `addr[7:2]` 回卷重新执行。所有 tb 都用固定拍数截断，不依赖停机信号。若答辩要求“停机”，需要先改契约再加 `halt`。
5. **Vivado Tcl Console 可能中文乱码**（GBK/UTF-8 差异），以 Icarus 日志和本报告的文本为准。
6. **不涉及**：任务书没有写明的评分细则、AI 辅助的评分口径。这些无法由代码验证，本报告不给结论。
7. **README 仍描述“空壳阶段”**，本次未改。README 属集成文档，且工作树里有上一轮未提交的修改，避免混在一起。

## 10. 本次改动清单

新增：

- `tb/tb_pc.v`、`tb/tb_imem.v`、`tb/tb_dmem.v`、`tb/tb_regfile.v`、`tb/tb_alu.v`、`tb/tb_branch_unit.v`、`tb/tb_imm_gen.v`、`tb/tb_decoder.v`
- `tb/tb_cpu_w3_sum.v`、`tb/tb_cpu_w4_all.v`、`tb/tb_cpu_w4_jal.v`、`tb/tb_cpu_w4_full.v`
- `prog/w3_sum.hex/.s`、`prog/w4_all.hex/.s`、`prog/w4_jal.hex/.s`、`prog/w4_full.hex/.s`
- `sim/vivado_gui_prep.tcl`（图形仿真前把 hex 复制到 xsim 工作目录）
- `docs/verification.md`（本文件）、`docs/waveforms/` 下 3 张图

修改：

- `rtl/` 8 个子模块（`pc`、`imem`、`dmem`、`regfile`、`alu`、`imm_gen`、`decoder`、`branch_unit`）
- `tb/tb_cpu_top.v`（从“空壳冒烟”升级为 W2 程序级）
- `sim/run_sim.tcl`（改为 `xvlog/xelab/xsim` 三段式）

未动：

- `rtl/cpu_top.v`（原有接线已符合契约）
- `docs/interface.md`（契约冻结）
- `README.md`、`prog/README.md`、`sim/README.md` 等上一轮文档改动（不属于本次）
