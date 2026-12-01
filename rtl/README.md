# rtl/ — 设计源码

一个模块一个文件，文件名 = 模块名（全小写下划线）。

## 该在这里的文件（9 个）

| 文件 | 状态 | Owner |
| --- | --- | --- |
| `pc.v` | 待创建 | 待认领 |
| `imem.v` | 待创建 | 待认领 |
| `decoder.v` | 待创建 | 待认领 |
| `imm_gen.v` | 待创建 | 待认领 |
| `regfile.v` | 待创建 | 待认领 |
| `alu.v` | 待创建 | 待认领 |
| `branch_unit.v` | 待创建 | 待认领 |
| `dmem.v` | 待创建 | 待认领 |
| `cpu_top.v` | 待创建 | 集成 |

## 不该在这里的

- ❌ testbench（放 `tb/`）
- ❌ `.xpr` / 工程缓存（放仓库外面）
- ❌ `alu_ctrl.v`（讲义 5.10 建议删除，不要建）
- ❌ 备份文件（`alu_old.v`、`alu_v2.v`）——git 就是干这个的，历史版本在 `git log` 里

## 规矩

1. **端口逐字照抄 [`docs/interface.md`](../docs/interface.md)**。
2. 纯 Verilog-2001，禁 `logic` / `always_comb`。
3. `case` 必须有 `default`，否则综合出 latch。
4. 新建文件时复制 [`docs/module_template.md`](../docs/module_template.md) 的骨架。
5. 一个模块只有一个 owner，别人不改。
