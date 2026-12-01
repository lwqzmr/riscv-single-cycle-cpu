# tb/ — 测试平台

命名规则：`tb_模块名.v`，和 `rtl/模块名.v` 一一对应。

| 文件 | 测什么 | Owner |
| --- | --- | --- |
| `tb_pc.v` | 复位清零、每个沿装 `pc_next` | 待认领 |
| `tb_imem.v` | `addr=0/4` 读出正确机器码 | 待认领 |
| `tb_decoder.v` | 喂一条指令，看一组控制信号 | 待认领 |
| `tb_imm_gen.v` | `addi x1,x0,-1` 必须出 `0xFFFFFFFF` | 待认领 |
| `tb_regfile.v` | x0 双保护、双读口同时读 | 待认领 |
| `tb_alu.v` | 四种运算、减法借位、非法运算码 | 待认领 |
| `tb_branch_unit.v` | beq 相等跳、bne 不等跳 | 待认领 |
| `tb_dmem.v` | `mem_we=0` 时不写 | 待认领 |
| `tb_cpu_top.v` | **已存在**：空壳阶段冒烟（复位 `pc=0`、跑 20 拍、无 X）；W2 后再扩成跑 `prog/w2_add_sw.hex` 的功能测试 | 集成 |

## 写法要求

1. **必须有明确期望值**，不能只打印不判断。用 `task check` 比对，对不上打 `FAIL`。
2. 打印统一格式：`PASS: ...` / `FAIL: ...`，最后打 `=== tb_xxx done ===`。
3. `$display` 放在 `negedge`（放 `posedge` 会和时钟沿抢同一时刻，打出来可能是上一拍的值）。
4. 时钟周期统一 `#5`（10ns）。
5. 复位保持 12ns 后释放。
6. 不要为了让测试通过而改期望值——**发现 FAIL 就说明设计有问题，去修 `rtl/`**。

## 模板

见 [`docs/module_template.md`](../docs/module_template.md) 第 4 节。
