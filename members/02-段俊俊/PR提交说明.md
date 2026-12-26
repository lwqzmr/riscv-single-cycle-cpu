# 02 段俊俊 · 第三轮提交说明（PR 文案 + 上传步骤）

## 0. 成果在哪

完整仓库工作副本（已把所有新文件放进 `members/02-段俊俊/`）：

```
C:\Users\duanjunjun\Doubao\chats\2026-12-26\new-chat\riscv-single-cycle-cpu
```

要上传的文件都在 `members\02-段俊俊\` 下。另外已单独整理了一份**只含本轮新文件**的干净上传目录（网页上传时直接全选这个目录里的内容拖进去即可，不会混进旧文件）：

```
C:\Users\duanjunjun\Doubao\chats\2026-12-26\new-chat\上传清单-第三轮\02-段俊俊\
```

本轮新文件清单：

```text
pipe_id_ex.v                       新增  本轮作业：ID/EX 段寄存器（19 路输出）
tb_pipe_id_ex.v                    新增  16 组用例 / 1178 项检查自测
第三轮说明.md                       新增  本轮说明（实现、覆盖、整机替换、文件清单）
波形补充说明.md                     新增  r1/r2/r3 三轮波形说明
r1_waveforms/                      新增  第一轮 imem 补图 2 张
r2_waveforms/                      新增  第二轮 lui/auipc 补图 3 张
r3_waveforms/                      新增  第三轮 pipe_id_ex 波形 3 张
r3_sim_self.txt                    新增  模块自测真实 PASS 输出
r3_sim_replace_hazards.txt         新增  替换后官方 tb_pipe_hazards PASS 输出
r3_sim_replace_cdemo.txt           新增  替换后官方 tb_pipe_c_demo PASS 输出
```

原有文件（`README.md`、`imem.v`、`tb_imem.v`、`tb_r2_02_lui_auipc.v`、`第二轮说明.md` 等）一个字没改。

---

## 1. 本机验证结论（都是 Vivado 2018.3 实跑）

| 项目 | 结果 |
| --- | --- |
| `tb_pipe_id_ex`（16 组用例） | `SUMMARY checks=1178 errors=0` → `=== tb_pipe_id_ex PASS: 0 error ===` |
| 用本人 `pipe_id_ex.v` 替换官方后跑 `tb_pipe_hazards` | 31 拍 `stalls=1, flushes=2, halt_pc=0x00000064`，15 项 PASS → `=== tb_pipe_hazards PASS: 0 error ===` |
| 用本人 `pipe_id_ex.v` 替换官方后跑 `tb_pipe_c_demo` | 198 拍 `stalls=10, flushes=25, halt_pc=0x00000084`，9 项 PASS → `=== tb_pipe_c_demo PASS: 0 error ===` |
| 波形 | r1 2 张 + r2 3 张 + r3 3 张，全部由真实 VCD 用 `tools/vcd_wave.py` 渲染 |

> 说明：本机只装了 Vivado 2018.3，没有 Icarus Verilog，所以没有跑 `iverilog -g2001 -Wall`；`xvlog` 零 error / 零 warning。`pipeline/rtl/pipe_id_ex.v` 没有改，只在临时目录里用它做了替换回归。

---

## 2. 提交方式（本机 git 访问 github.com 连接被重置，走网页上传）

> 本轮开始前 `git clone https://github.com/...` 在本机报 `Recv failure: Connection was reset`，且本机没有保存 GitHub 凭据，所以没法在命令行直接 push。沿用你前两轮的网页上传方式即可。

1. 打开分支 `hw/02-imem`：
   https://github.com/lwqzmr/riscv-single-cycle-cpu/tree/hw/02-imem
2. 确认左上角分支显示的是 **hw/02-imem**（不是 main）。
3. 进入目录 `members/02-段俊俊/`。
4. 点 **Add file → Upload files**，打开
   `C:\Users\duanjunjun\Doubao\chats\2026-12-26\new-chat\上传清单-第三轮\02-段俊俊\`，
   全选里面的 **7 个文件 + 3 个文件夹** 一起拖进上传框（文件夹直接拖，GitHub 会保留目录层级）：
   - `pipe_id_ex.v`
   - `tb_pipe_id_ex.v`
   - `第三轮说明.md`
   - `波形补充说明.md`
   - `r1_waveforms`（整个文件夹）
   - `r2_waveforms`（整个文件夹）
   - `r3_waveforms`（整个文件夹）
   - `r3_sim_self.txt`
   - `r3_sim_replace_hazards.txt`
   - `r3_sim_replace_cdemo.txt`
5. 页面底部 Commit message 填：

   ```text
   hw(02): 第三轮 pipe_id_ex 独立重写、自测与三轮波形补齐
   ```

   选择 **Commit directly to the hw/02-imem branch**，点 **Commit changes**。
6. 回到仓库首页，点黄色的 **Compare & pull request**（base 选 `main`，compare 选 `hw/02-imem`），把下面第 3 节的 PR 正文粘贴进去，点 **Create pull request**。

（如果你之后网络能正常 clone，也可以走命令行：`git clone -b hw/02-imem ...` → 用本文件夹覆盖 `members/02-段俊俊` → `git add members/02-段俊俊` → `git commit` → `git push`。）

---

## 3. PR 正文（直接复制）

标题建议：

```text
hw(02): 第三轮 pipe_id_ex 独立重写、自测与三轮波形补齐
```

正文：

```markdown
## 我改了什么

第三轮任务（02 段俊俊，段寄存器组）：按 `pipeline/docs/pipeline_interface.md` v1.0 §1.2 独立重写 `pipe_id_ex.v`，并编写自检 tb `tb_pipe_id_ex.v`（16 组用例 / 1178 项 `!==` 检查，覆盖异步复位、同步 flush 清全部控制插入气泡、19 路透传、拍中保持、walking-1 遍历、flush 与正常拍交替）。

同时把前两轮缺的波形补上：`r1_waveforms/`（imem 2 张）、`r2_waveforms/`（lui/auipc 3 张）、`r3_waveforms/`（pipe_id_ex 3 张），全部来自本机 Vivado 2018.3 真实仿真 VCD，用 `tools/vcd_wave.py` 渲染，并写了 `波形补充说明.md`。只新增 `members/02-段俊俊/` 下的文件，未改 `rtl/`、`pipeline/rtl/`、公共 `tb/`、`waveforms/` 及他人目录。

## 涉及文件

- [x] 只改了我自己 owner 的文件（没有动别人的模块）
- [x] 没有动 `rtl/cpu_top.v`、`docs/interface.md`、`.gitignore`、`pipeline/rtl/`

改动文件清单：

```
members/02-段俊俊/pipe_id_ex.v
members/02-段俊俊/tb_pipe_id_ex.v
members/02-段俊俊/第三轮说明.md
members/02-段俊俊/波形补充说明.md
members/02-段俊俊/r1_waveforms/r1_wave_imem_normal.png
members/02-段俊俊/r1_waveforms/r1_wave_imem_oob.png
members/02-段俊俊/r2_waveforms/r2_wave_lui_auipc_basic.png
members/02-段俊俊/r2_waveforms/r2_wave_auipc_variants.png
members/02-段俊俊/r2_waveforms/r2_wave_negative_imm_halt.png
members/02-段俊俊/r3_waveforms/r3_wave_reset_capture_flush.png
members/02-段俊俊/r3_waveforms/r3_wave_async_reset_release.png
members/02-段俊俊/r3_waveforms/r3_wave_walking_sweep.png
members/02-段俊俊/r3_sim_self.txt
members/02-段俊俊/r3_sim_replace_hazards.txt
members/02-段俊俊/r3_sim_replace_cdemo.txt
```

## 验收自检

- [x] 端口名 / 方向 / 位宽 / 顺序与 `pipeline/docs/pipeline_interface.md` §1.2 **逐字一致**（22 进 / 19 出）
- [x] 能单独编译，无语法错误、无 inferred latch 警告（Vivado 2018.3 `xvlog` 零 error / 零 warning）
- [x] 纯 Verilog-2001，没有 `logic` / `always_comb` / `interface`
- [x] 时序块用 `<=`，`always @(posedge clk or negedge rst_n)` 异步低有效复位
- [x] `!rst_n || flush` 时全部写使能 / 分支 / 跳转 / 停机控制清零（19 路进气泡态）
- [x] 自己的 tb 跑绿，见下方真实输出

## 仿真输出与波形截图

### 1. 模块自测（16 组用例 / 1178 项检查 / 0 error）

```text
$ xvlog --nolog members/02-段俊俊/pipe_id_ex.v members/02-段俊俊/tb_pipe_id_ex.v
（零 error / 零 warning）
$ xelab --nolog --debug typical tb_pipe_id_ex -s self_snap
Built simulation snapshot self_snap
$ xsim self_snap -R -nolog
run -all
PASS [T1_async_reset_no_clk] (checks so far=19)
...
PASS [T15_passthrough_walking_sweep] (checks so far=874)
PASS [T16_flush_passthrough_alternating] (checks so far=1178)
--------------------------------------------------
SUMMARY checks=1178 errors=0
=== tb_pipe_id_ex PASS: 0 error ===
```

### 2. 整机替换验证（用本目录 `pipe_id_ex.v` 替掉官方 `pipeline/rtl/pipe_id_ex.v`，其余 9 个 `rtl/` 子模块 + 6 个 `pipeline/rtl/` 模块保持 main 原样）

```text
$ xsim haz_snap -R -nolog       # pipeline/tb/tb_pipe_hazards.v
Pipeline finished in 31 cycles (stalls=1, flushes=2, halt_pc=0x00000064)
PASS [H1_ex_mem_fwd]: 0x00000019
...
PASS [halt_pc_exact]: 0x00000064
=== tb_pipe_hazards PASS: 0 error ===

$ xsim cdemo_snap -R -nolog     # pipeline/tb/tb_pipe_c_demo.v
Pipeline C-demo: 198 cycles (stalls=10, flushes=25, halt_pc=0x00000084)
PASS [arr[0]_sorted]: 0xfffffffd (-3)
...
PASS [halted_at_ebreak]: 0x00000084 (132)
=== tb_pipe_c_demo PASS: 0 error ===
```

拍数 / stalls / flushes 与冻结基线一致（31 拍 `stalls=1, flushes=2`；198 拍 `stalls=10, flushes=25`）。

### 3. 实际波形截图（`r3_waveforms/`，由本次仿真 VCD 经 `tools/vcd_wave.py` 渲染）

- `r3_wave_reset_capture_flush.png`（0–46 ns）：上电异步复位 → 5 ns 上升沿锁存 → 15 ns 锁存下一组 → 17 ns `flush=1`（沿前不穿透）→ 25 ns 上升沿 19 路气泡 → 35 ns 仍气泡 → 45 ns 撤 flush 后恢复透传。
- `r3_wave_async_reset_release.png`（44–67 ns）：46 ns 时钟高电平中途拉低 `rst_n` 立即清零（不等 55 ns 上升沿）→ 56 ns 释放后 65 ns 上升沿才重新锁存。
- `r3_wave_walking_sweep.png`（66–117 ns）：walking-1 多拍遍历，`id_*` 下一拍原样出现在 `ex_*`。

另外补齐前两轮波形：
- `r1_waveforms/`：`r1_wave_imem_normal.png`、`r1_wave_imem_oob.png`
- `r2_waveforms/`：`r2_wave_lui_auipc_basic.png`、`r2_wave_auipc_variants.png`、`r2_wave_negative_imm_halt.png`

## AI 辅助情况

- [ ] 没用 AI
- [x] 用了 AI，说明哪些部分、人工改了什么：

```
按仓库 for-ai.md 约定由 AI 助手（豆包）辅助：阅读 pipeline_interface.md §1.2 与 cpu_pipe_top.v、重写 pipe_id_ex.v、编写自检 tb、本地跑 Vivado 2018.3 xvlog/xelab/xsim、用 tools/vcd_wave.py 渲染 VCD 波形、整理第三轮说明与波形补充说明。仿真输出与波形均为本机真实运行结果。
```

## 需要集成注意什么

```
无。端口与 §1.2 逐字一致，可原位替换 pipeline/rtl/pipe_id_ex.v（已用官方两个整机 tb 替换验证通过）；未发现 v3.0 流水线底座 bug；r3_pipe_id_ex.vcd / xsim 产物未提交。
```
```

---

## 4. 提交前最后检查（可选）

提交后在 GitHub 的 PR 页面确认：

1. 文件清单只有 `members/02-段俊俊/` 下的新增文件（15 个），没有 `rtl/`、`pipeline/` 等公共文件。
2. PR 描述里已经有真实 `PASS: 0 error` 文本和波形截图说明。
3. DDL：2026-12-31 22:00 前创建 PR 即可。