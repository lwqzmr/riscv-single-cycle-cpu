# for-ai.md —— 给 AI 助手的入口（v3.0 单周期保底 + 5 级流水线探索）

> 如果你是一个 AI，被要求协助本组任意成员完成第三轮任务，**先读完本文件**，再读对应的接口契约与成员 README。

## 0. 一句话

中山大学《数字电路实验》期末大作业（第 5 组，15 人满编，纯 **Verilog-2001**）：
- **保底主干（`rtl/` + `tb/`）**：v2.1 完整 **RV32IM 单周期 CPU**（48 条指令，10 个模块，**19 / 19 PASS**，含裸机 C 冒泡排序 demo），**彻底锁死、禁止修改**。
- **第三轮探索（`pipeline/`）**：经典 **5 级顺序流水线 RV32IM**（100% 复用 `rtl/` 全部 9 个功能子模块，新增 4 级段寄存器 + `forwarding_unit` + `hazard_unit` + `cpu_pipe_top`），**Icarus (`-Wall`) 与 Vivado 2026.1 双路 PASS**（8 类冒险压测 + 冒泡排序 198 拍 `CPI≈1.49`）。

## 1. 必读文件

1. [`pipeline/docs/pipeline_interface.md`](pipeline/docs/pipeline_interface.md) —— **第三轮 5 级流水线冻结接口契约（唯一真源）**
2. [`docs/interface.md`](docs/interface.md) —— 单周期 v2.1 48 条指令编码与子模块接口
3. [`members/<对应成员>/README.md`](members/README.md) —— **该同学第二轮反馈 + 第三轮具体任务 + DDL（2026-12-31 22:00）**

## 2. 流水线目录结构（不要改 `rtl/` 与 `pipeline/rtl/`）

| 文件 | 职责 | 对应第三轮同学 |
| --- | --- | --- |
| `pipeline/rtl/pipe_if_id.v` | IF/ID 段寄存器（`flush > stall`） | 01 杨佳霖 |
| `pipeline/rtl/pipe_id_ex.v` | ID/EX 段寄存器（`flush` 清控制插气泡） | 02 段俊俊 |
| `pipeline/rtl/pipe_ex_mem.v` | EX/MEM 段寄存器（携带统一 `fwd_val`） | 04 李智鹏 |
| `pipeline/rtl/pipe_mem_wb.v` | MEM/WB 段寄存器 | 05 周祖阳 |
| `pipeline/rtl/hazard_unit.v` | Load-Use 1 拍停顿 + 跳转/停机冲刷 | 03 刘濮源 |
| `pipeline/rtl/forwarding_unit.v` | EX/MEM（高优先）与 MEM/WB 前递 | 06 甘文伟 |
| `pipeline/rtl/cpu_pipe_top.v` | 5 级流水线顶层（含 `WB→ID` 同拍直通） | 09 冉心定（冻结） |

## 3. 怎么跑仿真

```bash
# 跑单周期测试台（任选 tb/*.v）：
iverilog -g2001 -o out.vvp rtl/*.v tb/tb_cpu_rv32im_c_demo.v && vvp out.vvp

# 跑 5 级流水线测试台（注意：必须排除单周期 rtl/cpu_top.v！）：
iverilog -g2001 -Wall -o out_pipe.vvp rtl/pc.v rtl/imem.v rtl/decoder.v rtl/imm_gen.v rtl/regfile.v rtl/alu.v rtl/branch_unit.v rtl/dmem.v rtl/mul_unit.v pipeline/rtl/*.v pipeline/tb/tb_pipe_hazards.v && vvp out_pipe.vvp
```

## 4. 给 AI 助手的 5 条红线（第三轮）

1. **只修改该成员的 `members/<编号>-<姓名>/` 目录**，**严禁改动 `rtl/`、公共 `tb/`、`pipeline/rtl/`、`pipeline/tb/`、`waveforms/` 或其他同学目录**！
2. **纯 Verilog-2001**：禁用 `logic` / `always_comb` / `interface`，必须通过 `iverilog -g2001 -Wall`。
3. **避开中文路径 `$readmemh`**：Windows 下 Icarus/Vivado 读含中文路径会静默失败，请用 tb 内编码函数写入 `u_cpu.u_imem.mem[]` 或把 `.hex` 放纯英文 `prog/`。
4. **必须附真实 `PASS: 0 error` 文本 + 波形截图**（放 `members/<编号>-<姓名>/r3_waveforms/`），严禁伪造 PASS 输出。
5. 发现底座 bug 请登记在 `docs/issues.md`，不要私自修改公共文件。
