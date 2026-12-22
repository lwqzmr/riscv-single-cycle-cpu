#!/usr/bin/env python3
"""将 riscv-none-elf-objcopy 输出的裸二进制转换为 $readmemh 可用的 32 位 hex 清单。"""
import struct
import sys

def main():
    if len(sys.argv) != 3:
        print("用法: python bin2hex.py <input.bin> <output.hex>")
        sys.exit(1)
    data = open(sys.argv[1], "rb").read()
    pad = (-len(data)) % 4
    if pad:
        data += b"\x00" * pad
    with open(sys.argv[2], "w", encoding="utf-8", newline="\n") as f:
        for i in range(0, len(data), 4):
            word = struct.unpack("<I", data[i:i+4])[0]
            f.write(f"{word:08x}\n")
    print(f"已生成 {sys.argv[2]}（{len(data)//4} 条 32 位指令）")

if __name__ == "__main__":
    main()
