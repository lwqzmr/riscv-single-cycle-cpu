# -*- coding: utf-8 -*-
"""生成第二轮 bltu/bgeu 测试程序的机器码 + 参考模型推演。
编码严格按 GitHub v2.0 rtl：imm_gen 的 IMM_B、branch_unit 的无符号比较。
"""
MASK = 0xFFFFFFFF

def s32(x):
    x &= MASK
    return x - (1 << 32) if x & 0x80000000 else x

def sext(v, bits):
    """按 bits 位做符号扩展，返回 Python 有符号整数。"""
    v &= (1 << bits) - 1
    return v - (1 << bits) if v & (1 << (bits - 1)) else v

# ---- 汇编器：只实现本程序用到的 addi / bltu / bgeu / blt / bge / ebreak ----
def addi(rd, rs1, imm):
    imm &= 0xFFF
    return (imm << 20) | (rs1 << 15) | (0b000 << 12) | (rd << 7) | 0b0010011

def branch(funct3, rs1, rs2, imm):
    # B 型：imm[12|10:5]@31:25, rs2@24:20, rs1@19:15, f3@14:12, imm[4:1|11]@11:7
    assert imm % 2 == 0 and -4096 <= imm <= 4094
    u = imm & MASK
    b12 = (u >> 12) & 1
    b105 = (u >> 5) & 0x3F
    b41 = (u >> 1) & 0xF
    b11 = (u >> 11) & 1
    return (b12 << 31) | (b105 << 25) | (rs2 << 20) | (rs1 << 15) | \
           (funct3 << 12) | (b41 << 8) | (b11 << 7) | 0b1100011

EBREAK = 0x00100073

# funct3: blt=100, bge=101, bltu=110, bgeu=111
F3 = {"blt": 0b100, "bge": 0b101, "bltu": 0b110, "bgeu": 0b111}

# ---- 程序：用哨兵寄存器判定分支是否跳 ----
# 地址 : 指令                         注释
prog = [
    (0x00, addi(1, 0, -1),      "addi x1,x0,-1     # x1 = 0xFFFFFFFF"),
    (0x04, addi(2, 0, 1),       "addi x2,x0,1      # x2 = 0x00000001"),
    # 边界1：有符号 -1 < 1，无符号 0xFFFFFFFF > 1
    (0x08, branch(F3["bltu"], 1, 2, 8),  "bltu x1,x2,8    # 无符号 -1(0xFFFFFFFF) > 1 -> 不跳"),
    (0x0C, addi(5, 0, 11),      "addi x5,x0,11     # 顺序执行标记 A：x5=11"),
    (0x10, branch(F3["bgeu"], 1, 2, 8),  "bgeu x1,x2,8    # 无符号 0xFFFFFFFF >= 1 -> 跳"),
    (0x14, addi(6, 0, 99),      "addi x6,x0,99     # 被跳过哨兵：x6 应保持 0"),
    (0x18, addi(7, 0, 33),      "addi x7,x0,33     # 跳转落点：x7=33"),
    # 边界2：相等
    (0x1C, addi(3, 0, 5),       "addi x3,x0,5      # x3 = 5"),
    (0x20, addi(4, 0, 5),       "addi x4,x0,5      # x4 = 5"),
    (0x24, branch(F3["bltu"], 3, 4, 8),  "bltu x3,x4,8    # 相等 -> 不跳"),
    (0x28, addi(8, 0, 44),      "addi x8,x0,44     # 顺序执行标记 B：x8=44"),
    (0x2C, branch(F3["bgeu"], 3, 4, 8),  "bgeu x3,x4,8    # 相等 -> 跳"),
    (0x30, addi(9, 0, 99),      "addi x9,x0,99     # 被跳过哨兵：x9 应保持 0"),
    (0x34, addi(10, 0, 55),     "addi x10,x0,55    # 跳转落点：x10=55"),
    (0x38, EBREAK,              "ebreak            # 停机"),
]

# ---- 导出 hex ----
with open("new_part12_r2/r2_12_bltu_bgeu.hex", "w", encoding="utf-8") as f:
    for addr, code, _ in prog:
        f.write(f"{code:08X}\n")

# ---- 参考模型：逐拍推演 ----
imem = {addr: code for addr, code, _ in prog}
regs = [0] * 32
pc = 0
rows = []
for n in range(1, 30):
    instr = imem.get(pc, EBREAK)
    opcode = instr & 0x7F
    funct3 = (instr >> 12) & 7
    rd = (instr >> 7) & 0x1F
    rs1 = (instr >> 15) & 0x1F
    rs2 = (instr >> 20) & 0x1F
    op = "?"
    taken = 0
    branch_op = "000"
    pc_next = pc + 4
    wdata = None
    if opcode == 0x13 and funct3 == 0:  # addi
        op = "addi"
        imm = sext(instr >> 20, 12)   # 12 位立即数符号扩展（对齐 imm_gen 的 {{20{sign}},instr[31:20]}）
        wdata = (regs[rs1] + imm) & MASK
        if rd: regs[rd] = wdata
    elif opcode == 0x63:  # branch
        imm = s32(((instr >> 31) << 12) | (((instr >> 7) & 1) << 11) |
                  (((instr >> 25) & 0x3F) << 5) | (((instr >> 8) & 0xF) << 1))
        a, b = regs[rs1], regs[rs2]
        if funct3 == 0b110:
            op = "bltu"; branch_op = "101"; taken = 1 if (a < b) else 0
        elif funct3 == 0b111:
            op = "bgeu"; branch_op = "110"; taken = 1 if (a >= b) else 0
        elif funct3 == 0b100:
            op = "blt"; branch_op = "011"; taken = 1 if (s32(a) < s32(b)) else 0
        elif funct3 == 0b101:
            op = "bge"; branch_op = "100"; taken = 1 if (s32(a) >= s32(b)) else 0
        if taken: pc_next = (pc + imm) & MASK
    elif opcode == 0x73:  # ebreak
        op = "ebreak"
        pc_next = pc
    rows.append(dict(n=n, pc=pc, instr=instr, op=op, rd=rd, rs1=rs1, rs2=rs2,
                     branch_op=branch_op, taken=taken, pc_next=pc_next, wdata=wdata))
    if op == "ebreak":
        break
    pc = pc_next

print("=== 逐拍推演 ===")
for r in rows:
    wd = f"wdata=0x{r['wdata']:08X}" if r["wdata"] is not None else ""
    print(f"{r['n']:2d} pc=0x{r['pc']:04X} instr=0x{r['instr']:08X} {r['op']:<6s} "
          f"branch_op={r['branch_op']} taken={r['taken']} pc_next=0x{r['pc_next']:04X} {wd}")
print("\n=== 终态 ===")
for i in [1, 2, 3, 4, 5, 6, 7, 8, 9, 10]:
    print(f"x{i}=0x{regs[i]:08X} ({regs[i]})")

exp = {1: 0xFFFFFFFF, 2: 1, 3: 5, 4: 5, 5: 11, 6: 0, 7: 33, 8: 44, 9: 0, 10: 55}
errs = [i for i, v in exp.items() if regs[i] != v]
print("\n=== 断言 ===")
print("x1=0xFFFFFFFF 无符号最大:", "OK" if regs[1] == 0xFFFFFFFF else "FAIL")
print("边界1 bltu 不跳 -> x5=11:", "OK" if regs[5] == 11 else "FAIL")
print("边界1 bgeu 跳 -> 哨兵x6=0, 落点x7=33:", "OK" if (regs[6] == 0 and regs[7] == 33) else "FAIL")
print("边界2 相等 bltu 不跳 -> x8=44:", "OK" if regs[8] == 44 else "FAIL")
print("边界2 相等 bgeu 跳 -> 哨兵x9=0, 落点x10=55:", "OK" if (regs[9] == 0 and regs[10] == 55) else "FAIL")
print("=== 参考模型:", "PASS: 0 error ===" if not errs else f"FAIL: {errs} ===")
