# bare-metal C 示例与工具链说明

本目录演示如何在 **v2.1 RV32IM 单周期 CPU** 上运行裸机 C 程序：

- `demo.c`：冒泡排序 `{9, -3, 7, 1, 5}` + 函数调用 `poly(9, 7) = 66`
- `start.S`：最小启动代码（设置 `sp=0x3FC` → 调用 `main` → `ebreak` 停机）
- `link.ld`：适配 1 KB `imem` + 1 KB `dmem` 的最小链接脚本
- `bin2hex.py`：把裸 `.bin` 转成 32 位小端序 `.hex`
- 等效机器码整机验证台：`tb/tb_cpu_rv32im_c_demo.v`（已实测 **133 拍 PASS: 0 error**）

## 若本机安装了 `riscv-none-elf-gcc`（xPack GNU RISC-V Embedded GCC）

```bash
riscv-none-elf-gcc -march=rv32im -mabi=ilp32 -O2 -nostdlib -ffreestanding -T link.ld start.S demo.c -o demo.elf
riscv-none-elf-objcopy -O binary -j .text demo.elf demo.bin
python bin2hex.py demo.bin demo.hex
```
