# prog/ — 测试程序（机器码）

仿真时用 `$readmemh` 把 `.hex` 灌进 `imem`。每个 `.hex` 必须配一个**同名 `.s`** 汇编清单，否则没人看得懂这串 0 和 1。

## 命名规则

`w<周次>_<用途>.hex` + `w<周次>_<用途>.s`

| 文件 | 用途 | 期望结果 |
| --- | --- | --- |
| `w2_add_sw.hex` | 第 2 周验收：addi / addi / add / sw | `mem[0] = 8` |
| （待补）`w3_sum.hex` | 第 3 周：1 到 10 求和 | `mem[0] = 55` |
| （待补）`w4_all.hex` | 第 4 周：and / or / lw 全套 | 三个已知地址全对（and=3 / or=15 / sub=12）；第四个地址待定义 |

## `.hex` 格式

- 一行一个 32 位字，**十六进制、不带 `0x`**
- 地址按行号递增（第 0 行 = 地址 0x00，第 1 行 = 0x04 ……）
- 空行会被跳过，注释用 `//` 开头（`$readmemh` 支持）
- 文件编码 UTF-8、换行 CRLF

## 在 testbench 里怎么用

```verilog
reg [31:0] imem [0:63];

initial begin
    $readmemh("../../prog/w2_add_sw.hex", imem);   // 路径相对 Vivado 的仿真运行目录
end
```

> 路径是最容易翻车的地方：Vivado 仿真时的工作目录是 `<工程>/<工程名>.sim/sim_1/behav/xsim`，
> 所以要么写绝对路径，要么把 `.hex` 复制到工程目录。
> 跑不通先 `$display` 打印 `imem[0]`，看看是不是全 `x`。

## 怎么把汇编变成机器码

1. 装 RISC-V 工具链（`riscv64-unknown-elf-as` / `objcopy`），或
2. 用在线汇编器（搜 "RISC-V assembler online"），或
3. 手工按格式拼（讲义第四章有每种格式的位段表，10 条指令手拼一遍对理解帮助极大）。

生成后用 `objdump -d` 对照检查前几条，确认 PC 从 0 开始、指令条数对得上。
