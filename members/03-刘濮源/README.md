# 03 · 刘濮源 · `decoder.v` 主译码器

## 本周交这三样

| 文件 | 放什么 | 合格标准 |
| --- | --- | --- |
| `decoder.v` | 照 `docs/interface.md` 的端口，**不看 `rtl/decoder.v`** 从零写一遍 | 端口逐字一致，能进顶层编译 |
| `tb_decoder.v` | 你自己的激励 | ≥5 个用例，必须含 **10 条指令 × 8 个控制信号逐条比对**，跑出 `PASS: 0 error` |
| `说明.md` | 差异清单 | 和 `rtl/decoder.v` 比：哪里不同、谁更好、为什么 |

## 自测（在仓库根目录执行）

```
iverilog -g2001 -o out.vvp members/03-刘濮源/decoder.v members/03-刘濮源/tb_decoder.v
vvp out.vvp
```

看到 `=== tb_decoder PASS: 0 error ===` 才算过。

## 规矩

- 本目录**不参与** `rtl/` 的编译，也不进 Vivado 工程。改坏了不影响主工程，随便试。
- 只改自己这个目录，不要动别人的，也不要直接改 `rtl/decoder.v`。
- `out.vvp`、`*.vcd` 不要提交（已在 `.gitignore` 里）。
- 你的版本比原版好，验收后由集成合进 `rtl/decoder.v`；不如原版就留在这里当作业，主工程不动。
