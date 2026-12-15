"""RISC-V 单周期 CPU 参考模型：按 rtl/ 的真值表逐拍推演，用于判读记录核对。
只读 hex，不依赖仿真器；输出每拍 PC / 指令 / 控制信号 / 结果。
"""
import sys

MASK = 0xFFFFFFFF

def s32(x):
    x &= MASK
    return x - (1 << 32) if x & (1 << 31) else x

def imm_of(instr, sel):
    if sel == 0:  # I
        v = instr >> 20
    elif sel == 1:  # S
        v = ((instr >> 25) << 5) | ((instr >> 7) & 0x1F)
    elif sel == 2:  # B
        v = (((instr >> 31) & 1) << 12) | (((instr >> 7) & 1) << 11) | \
            (((instr >> 25) & 0x3F) << 5) | (((instr >> 8) & 0xF) << 1)
    elif sel == 3:  # J
        v = (((instr >> 31) & 1) << 20) | (((instr >> 12) & 0xFF) << 12) | \
            (((instr >> 20) & 1) << 11) | (((instr >> 21) & 0x3FF) << 1)
    else:
        v = 0
    if sel in (0, 1) and v & 0x800:
        v -= 1 << 12
    if sel == 2 and v & 0x1000:
        v -= 1 << 13
    if sel == 3 and v & 0x100000:
        v -= 1 << 21
    return v

def decode(instr):
    op = instr & 0x7F
    f3 = (instr >> 12) & 7
    f7 = (instr >> 25) & 0x7F
    rd = (instr >> 7) & 0x1F
    rs1 = (instr >> 15) & 0x1F
    rs2 = (instr >> 20) & 0x1F
    c = dict(reg_we=0, mem_we=0, wb_sel=0, imm_sel=0, alu_op=0,
             alu_b_sel=0, branch_op=0, jump=0, rd=rd, rs1=rs1, rs2=rs2)
    if op == 0x13 and f3 == 0:
        c.update(name="addi", reg_we=1, imm_sel=0, alu_op=0, alu_b_sel=1)
    elif op == 0x33:
        if f3 == 0 and f7 == 0:
            c.update(name="add", reg_we=1)
        elif f3 == 0 and f7 == 0x20:
            c.update(name="sub", reg_we=1, alu_op=1)
        elif f3 == 7:
            c.update(name="and", reg_we=1, alu_op=2)
        elif f3 == 6:
            c.update(name="or", reg_we=1, alu_op=3)
        else:
            c.update(name="illegal")
    elif op == 0x03 and f3 == 2:
        c.update(name="lw", reg_we=1, wb_sel=1, imm_sel=0, alu_op=0, alu_b_sel=1)
    elif op == 0x23 and f3 == 2:
        c.update(name="sw", mem_we=1, imm_sel=1, alu_op=0, alu_b_sel=1)
    elif op == 0x63:
        if f3 == 0:
            c.update(name="beq", imm_sel=2, alu_op=0, alu_b_sel=1, branch_op=1)
        elif f3 == 1:
            c.update(name="bne", imm_sel=2, alu_op=0, alu_b_sel=1, branch_op=2)
        else:
            c.update(name="illegal_branch", imm_sel=2, alu_b_sel=1)
    elif op == 0x6F:
        c.update(name="jal", reg_we=1, wb_sel=2, imm_sel=3, alu_op=0,
                 alu_b_sel=1, jump=1)
    else:
        c.update(name="illegal")
    return c

def alu(a, b, op):
    if op == 0:
        return (a + b) & MASK
    if op == 1:
        return (a - b) & MASK
    if op == 2:
        return a & b
    if op == 3:
        return a | b
    return 0

def run(path, cycles):
    imem = {}
    i = 0
    with open(path, encoding="utf-8") as f:
        for line in f:
            line = line.strip()
            if not line or line.startswith("//"):
                continue
            imem[4 * i] = int(line, 16)
            i += 1
    regs = [0] * 32
    mem = {}
    pc = 0
    rows = []
    for n in range(1, cycles + 1):
        instr = imem.get(pc, 0x00000013)
        c = decode(instr)
        imm = imm_of(instr, c["imm_sel"])
        rs1 = 0 if c["rs1"] == 0 else regs[c["rs1"]]
        rs2 = 0 if c["rs2"] == 0 else regs[c["rs2"]]
        alu_a = pc if (c["jump"] or c["branch_op"]) else rs1
        alu_b = imm if c["alu_b_sel"] else rs2
        y = alu(alu_a, alu_b, c["alu_op"])
        bo = c["branch_op"]
        taken = 1 if (bo == 1 and rs1 == rs2) or (bo == 2 and rs1 != rs2) else 0
        pc_sel = c["jump"] or taken
        pc_next = y if pc_sel else (pc + 4) & MASK
        rdata = mem.get(y & MASK, 0)
        wdata = rdata if c["wb_sel"] == 1 else ((pc + 4) & MASK) if c["wb_sel"] == 2 else y
        rows.append(dict(n=n, pc=pc, instr=instr, name=c["name"], imm=imm,
                         rs1=rs1, rs2=rs2, alu_a=alu_a, alu_b=alu_b, alu_y=y,
                         reg_we=c["reg_we"], mem_we=c["mem_we"], wb_sel=c["wb_sel"],
                         branch_op=bo, taken=taken, jump=c["jump"], pc_next=pc_next,
                         rd=c["rd"], wdata=wdata, rs1_data=regs[c["rs1"]],
                         rs2_data=regs[c["rs2"]]))
        # 上升沿写回
        if c["reg_we"] and c["rd"] != 0:
            regs[c["rd"]] = wdata
        if c["mem_we"]:
            mem[y & MASK] = rs2
        pc = pc_next
    return rows, regs, mem

EXPECTED_REGS = {
    1: 8, 2: 5, 3: 0, 4: 7, 5: 1, 6: 0,
    7: 2, 8: 0x34, 9: 0, 10: 0, 11: 3, 12: 0,
}
EXPECTED_MEM = {0: 3}


def main():
    path = sys.argv[1] if len(sys.argv) > 1 else "12_ctrl_flow.hex"
    cycles = int(sys.argv[2]) if len(sys.argv) > 2 else 15
    rows, regs, mem = run(path, cycles)
    for r in rows:
        print(f"{r['n']:2d} pc=0x{r['pc']:04X} instr=0x{r['instr']:08X} {r['name']:<6s} "
              f"imm={r['imm']:4d} alu_a=0x{r['alu_a']:04X} alu_b=0x{r['alu_b']:04X} "
              f"alu_y=0x{r['alu_y']:04X} reg_we={r['reg_we']} mem_we={r['mem_we']} "
              f"wb_sel={r['wb_sel']:02b} bo={r['branch_op']:02b} taken={r['taken']} "
              f"jump={r['jump']} pc_next=0x{r['pc_next']:04X} rd=x{r['rd']} wdata=0x{r['wdata']:04X}")
    print("REGS:", " ".join(f"x{i}=0x{regs[i]:08X}" for i in range(1, 13)))
    print("MEM:", " ".join(f"mem[{a}]=0x{v:08X}" for a, v in sorted(mem.items())))

    errors = []
    for idx, exp in EXPECTED_REGS.items():
        if regs[idx] != exp:
            errors.append(f"x{idx}=0x{regs[idx]:08X}, exp 0x{exp:08X}")
    for addr, exp in EXPECTED_MEM.items():
        if mem.get(addr, 0) != exp:
            errors.append(f"mem[{addr}]=0x{mem.get(addr, 0):08X}, exp 0x{exp:08X}")
    # 四条控制流路径必须在取指序列里出现，且跳过的指令不能被取到
    pcs = [r["pc"] for r in rows]
    for label, pc in [("beq 命中落点", 0x10), ("bne 不命中顺序", 0x18),
                      ("bne 命中落点", 0x28), ("beq 不命中顺序", 0x2C),
                      ("jal 落点", 0x3C), ("jal x0 落点", 0x48)]:
        if pc not in pcs:
            errors.append(f"{label} 0x{pc:02X} 未出现在取指序列")
    for pc in (0x0C, 0x24, 0x34, 0x38, 0x44):
        if pc in pcs:
            errors.append(f"被跳过的指令 0x{pc:02X} 竟被执行")
    if errors:
        for e in errors:
            print("FAIL:", e)
        print("=== 12_ctrl_flow_check FAIL:", len(errors), "error ===")
        return 1
    print("=== 12_ctrl_flow_check PASS: 0 error ===")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
