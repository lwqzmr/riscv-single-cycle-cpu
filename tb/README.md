# tb/ — 测试平台

命名规则：`tb_模块名.v`，和 `rtl/模块名.v` 一一对应。

| 文件 | 测什么 | 状态 |
| --- | --- | --- |
| `tb_pc.v` | 复位清零、每个沿装 `pc_next` | 已实现，PASS |
| `tb_imem.v` | `addr=0/4/8/C/10` 读出 W2 机器码；`addr[7:2]` 对齐；未加载区为 nop | 已实现，PASS |
| `tb_decoder.v` | 10 条指令 + 非法指令 + 非法 `funct7` 的 8 个控制信号 | 已实现，PASS |
| `tb_imm_gen.v` | 15 条真实机器码回代，覆盖 I/S/B/J 与负数符号扩展 | 已实现，PASS |
| `tb_regfile.v` | x0 双保护、双读口同时读 | 已实现，PASS |
| `tb_alu.v` | 四种运算、加减回绕、非法运算码 | 已实现，PASS |
| `tb_branch_unit.v` | 00/01/10/11 四态 × beq/bne 相等与不等 | 已实现，PASS |
| `tb_dmem.v` | `mem_we=0` 时不写、写后读、同址覆盖 | 已实现，PASS |
| `tb_cpu_top.v` | W2 程序级：x1=5 / x2=3 / x3=8 / mem[0]=8，pc 每拍 +4 | 已实现，PASS |
| `tb_cpu_w3_sum.v` | 1+2+…+10 循环：x1=55、mem[0]=55、循环入口命中 10 次 | 已实现，PASS |
| `tb_cpu_w4_all.v` | and/or/sub/lw/sw：mem[0..3]=3/15/12/3 | 已实现，PASS |
| `tb_cpu_w4_jal.v` | jal 链接地址 0x08，跳过两条 sw | 已实现，PASS |
| `tb_cpu_w4_full.v` | 10 条指令全量回归：14 个寄存器 + 7 个内存字 | 已实现，PASS |

完整验证记录见 [`docs/verification.md`](../docs/verification.md)。

## 写法要求

1. **必须有明确期望值**，不能只打印不判断。用 `task check` 比对，对不上打 `FAIL`。
2. 打印统一格式：`PASS: ...` / `FAIL: ...`，最后打 `=== tb_xxx done ===`。
3. `$display` 放在 `negedge`（放 `posedge` 会和时钟沿抢同一时刻，打出来可能是上一拍的值）。
4. 时钟周期统一 `#5`（10ns）。
5. 复位保持 12ns 后释放。
6. 不要为了让测试通过而改期望值——**发现 FAIL 就说明设计有问题，去修 `rtl/`**。

## 模板

见 [`docs/module_template.md`](../docs/module_template.md) 第 4 节。
