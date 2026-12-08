#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
build_ppt.py —— 生成《RISC-V 单周期 CPU 设计》课堂汇报 PPT（16:9，18 页）

内容按任务书要求组织：整体架构 / 实现的指令 / 主要模块与控制逻辑 / 成员分工，
并按 11~12 分钟的讲述节奏分配篇幅。
"""

import os

from pptx import Presentation
from pptx.dml.color import RGBColor
from pptx.enum.shapes import MSO_CONNECTOR, MSO_SHAPE
from pptx.enum.text import MSO_ANCHOR, PP_ALIGN
from pptx.oxml.ns import qn
from pptx.util import Emu, Inches, Pt

BASE = os.path.dirname(os.path.abspath(__file__))
# 波形图可能和脚本同目录，也可能在 vivado/ 下（交付包布局），自动选存在的那个
ASSET = BASE if os.path.isdir(os.path.join(BASE, "waveforms")) else os.path.join(BASE, "vivado")
ROOT = ASSET
OUT = os.path.join(BASE, "答辩PPT_v2.pptx")

NAVY = RGBColor(0x12, 0x3F, 0x7C)
TEAL = RGBColor(0x0F, 0x6B, 0x52)
INK = RGBColor(0x1F, 0x23, 0x28)
GRAY = RGBColor(0x6B, 0x72, 0x7A)
LIGHT = RGBColor(0xF2, 0xF4, 0xF7)
WHITE = RGBColor(0xFF, 0xFF, 0xFF)
AMBER = RGBColor(0xB4, 0x6A, 0x00)

FONT = "微软雅黑"
MONO = "Consolas"

W, H = Inches(13.333), Inches(7.5)


# --------------------------------------------------------------------------
# 基础工具
# --------------------------------------------------------------------------
def rect(slide, x, y, w, h, fill=None, line=None, radius=None, shadow=False):
    shp_type = MSO_SHAPE.ROUNDED_RECTANGLE if radius else MSO_SHAPE.RECTANGLE
    s = slide.shapes.add_shape(shp_type, Inches(x), Inches(y), Inches(w), Inches(h))
    if fill is None:
        s.fill.background()
    else:
        s.fill.solid(); s.fill.fore_color.rgb = fill
    if line is None:
        s.line.fill.background()
    else:
        s.line.color.rgb = line; s.line.width = Pt(1.1)
    if not shadow:
        s.shadow.inherit = False
    if radius:
        try:
            s.adjustments[0] = 0.08
        except Exception:
            pass
    s.text_frame.text = ""
    return s


def text(slide, x, y, w, h, s, size=18, bold=False, color=INK,
         align=PP_ALIGN.LEFT, font=FONT, anchor=MSO_ANCHOR.TOP,
         line_spacing=1.15, space_after=4):
    tb = slide.shapes.add_textbox(Inches(x), Inches(y), Inches(w), Inches(h))
    tf = tb.text_frame
    tf.word_wrap = True
    tf.vertical_anchor = anchor
    tf.margin_left = tf.margin_right = Emu(0)
    tf.margin_top = tf.margin_bottom = Emu(0)
    lines = s if isinstance(s, list) else [s]
    for i, ln in enumerate(lines):
        p = tf.paragraphs[0] if i == 0 else tf.add_paragraph()
        p.alignment = align
        p.line_spacing = line_spacing
        p.space_after = Pt(space_after)
        r = p.add_run(); r.text = ln
        r.font.size = Pt(size); r.font.bold = bold
        r.font.color.rgb = color; r.font.name = font
        r._r.get_or_add_rPr().set(qn("a:ea"), font)
    return tb


def arrow(slide, x1, y1, x2, y2, color=GRAY, width=1.4):
    c = slide.shapes.add_connector(MSO_CONNECTOR.STRAIGHT,
                                   Inches(x1), Inches(y1), Inches(x2), Inches(y2))
    c.line.color.rgb = color
    c.line.width = Pt(width)
    ln = c.line._get_or_add_ln()
    tail = ln.makeelement(qn("a:tailEnd"), {"type": "triangle", "w": "med", "len": "med"})
    ln.append(tail)
    return c


def page(slide, idx, total=18):
    text(slide, 0.6, 6.93, 6.0, 0.32, "RISC-V 单周期 CPU 设计  ·  数字电路实验期末大作业",
         size=9.5, color=GRAY)
    text(slide, 11.9, 6.93, 0.85, 0.32, "%02d / %d" % (idx, total),
         size=9.5, color=GRAY, align=PP_ALIGN.RIGHT)


def header(slide, kicker, title, idx):
    rect(slide, 0.6, 0.62, 0.09, 0.62, fill=NAVY)
    text(slide, 0.85, 0.55, 11.0, 0.3, kicker, size=11, color=TEAL, bold=True)
    text(slide, 0.85, 0.82, 11.6, 0.55, title, size=27, bold=True, color=INK)
    page(slide, idx)


def bullets(slide, x, y, w, items, size=17, gap=1.05, color=INK, bullet_color=NAVY):
    cy = y
    for it in items:
        if isinstance(it, tuple):
            head, detail = it
        else:
            head, detail = it, None
        rect(slide, x, cy + 0.085, 0.075, 0.075, fill=bullet_color)
        text(slide, x + 0.25, cy - 0.03, w - 0.25, 0.4, head, size=size,
             bold=True, color=color)
        if detail:
            text(slide, x + 0.25, cy + 0.34, w - 0.25, 0.42, detail,
                 size=size - 4, color=GRAY, line_spacing=1.2)
        cy += gap
    return cy


def table(slide, x, y, w, headers, rows, col_w=None, fs=12, row_h=0.34,
          head_fill=NAVY, highlight=None):
    n_r, n_c = len(rows) + 1, len(headers)
    tbl_h = row_h * n_r
    gt = slide.shapes.add_table(n_r, n_c, Inches(x), Inches(y), Inches(w), Inches(tbl_h))
    t = gt.table
    t.first_row = False
    t.horz_banding = False
    if col_w:
        for i, cw in enumerate(col_w):
            t.columns[i].width = Inches(cw)
    for j, hd in enumerate(headers):
        cell = t.cell(0, j)
        cell.fill.solid(); cell.fill.fore_color.rgb = head_fill
        cell.margin_left = cell.margin_right = Emu(50000)
        cell.margin_top = cell.margin_bottom = Emu(20000)
        cell.vertical_anchor = MSO_ANCHOR.MIDDLE
        p = cell.text_frame.paragraphs[0]
        p.alignment = PP_ALIGN.CENTER
        r = p.add_run(); r.text = hd
        r.font.size = Pt(fs); r.font.bold = True; r.font.color.rgb = WHITE
        r.font.name = FONT
    for i, row in enumerate(rows, start=1):
        for j, val in enumerate(row):
            cell = t.cell(i, j)
            cell.fill.solid()
            cell.fill.fore_color.rgb = (LIGHT if i % 2 == 0 else WHITE)
            cell.margin_left = cell.margin_right = Emu(50000)
            cell.margin_top = cell.margin_bottom = Emu(15000)
            cell.vertical_anchor = MSO_ANCHOR.MIDDLE
            p = cell.text_frame.paragraphs[0]
            p.alignment = PP_ALIGN.CENTER if j else PP_ALIGN.LEFT
            r = p.add_run(); r.text = str(val)
            mono = all(ch in "0123456789ABCDEFabcdefx— " for ch in str(val)) and len(str(val)) > 3
            r.font.name = MONO if mono else FONT
            r.font.size = Pt(fs - 0.5 if mono else fs)
            r.font.color.rgb = INK
            if highlight and (i, j) in highlight:
                r.font.bold = True
                r.font.color.rgb = AMBER
    return t


def code_panel(slide, x, y, w, h, lines, fs=12):
    rect(slide, x, y, w, h, fill=RGBColor(0xF7, 0xF8, 0xFA),
         line=RGBColor(0xDC, 0xE1, 0xE6))
    tb = slide.shapes.add_textbox(Inches(x + 0.18), Inches(y + 0.12),
                                  Inches(w - 0.36), Inches(h - 0.24))
    tf = tb.text_frame; tf.word_wrap = True
    for i, ln in enumerate(lines):
        p = tf.paragraphs[0] if i == 0 else tf.add_paragraph()
        p.line_spacing = 1.05
        p.space_after = Pt(0)
        r = p.add_run(); r.text = ln if ln else " "
        r.font.size = Pt(fs); r.font.name = MONO
        r.font.color.rgb = RGBColor(0x22, 0x2A, 0x35)


def new_slide(prs):
    return prs.slides.add_slide(prs.slide_layouts[6])


# --------------------------------------------------------------------------
# 各页
# --------------------------------------------------------------------------
def s01_cover(prs):
    s = new_slide(prs)
    bg = rect(s, 0, 0, 13.333, 7.5, fill=NAVY)
    rect(s, 0, 5.2, 13.333, 0.02, fill=RGBColor(0x2E, 0x5F, 0xA8))
    text(s, 0.95, 1.55, 11.0, 0.4, "中山大学 · 数字电路实验 · 期末大作业",
         size=14, color=RGBColor(0xA8, 0xC4, 0xE8))
    text(s, 0.95, 2.05, 12.0, 1.0, "RISC-V 单周期 CPU 设计", size=46, bold=True, color=WHITE)
    text(s, 0.95, 3.05, 12.0, 0.6, "从指令语义推出电路 —— 十条指令、九个模块、一次可复现的验证",
         size=17, color=RGBColor(0xC7, 0xD8, 0xEE))
    text(s, 0.95, 5.55, 6.0, 1.2,
         ["【组号】 · 14 人（硬件 9 / 软件 4 / 文档 1）", "汇报人：【姓名】", "2026 年 12 月"],
         size=13, color=RGBColor(0xC7, 0xD8, 0xEE), line_spacing=1.5)


def s02_agenda(prs):
    s = new_slide(prs)
    header(s, "AGENDA", "汇报内容", 2)
    items = [("01", "任务与边界", "我们要做什么，任务书留了哪些自由度"),
             ("02", "整体架构", "单周期怎么跑、九个模块怎么分工"),
             ("03", "指令与控制逻辑", "十条指令、五种格式、八个控制信号"),
             ("04", "模块设计要点", "decoder / imm_gen / regfile / 顶层三选一"),
             ("05", "验证与结果", "三层验证、波形证据、13/13 回归"),
             ("06", "分工与计划", "9 硬件 + 4 软件 + 1 文档，下周怎么优化")]
    x, y = 0.9, 1.85
    for i, (num, t, d) in enumerate(items):
        col = i % 2
        row = i // 2
        bx = x + col * 5.9
        by = y + row * 1.62
        rect(s, bx, by, 5.4, 1.28, fill=LIGHT, line=None, radius=True)
        text(s, bx + 0.28, by + 0.26, 0.9, 0.6, num, size=26, bold=True, color=NAVY)
        text(s, bx + 1.15, by + 0.24, 4.0, 0.4, t, size=18, bold=True, color=INK)
        text(s, bx + 1.15, by + 0.72, 4.0, 0.4, d, size=12.5, color=GRAY)


def s03_task(prs):
    s = new_slide(prs)
    header(s, "01 任务与边界", "任务书给了三句话，其中一句是关键", 3)
    text(s, 0.9, 1.62, 11.4, 0.5,
         "用 Verilog 完成 32 位 RISC-V 单周期 CPU，RTL 设计、模块集成、自主验证和功能仿真。",
         size=16, color=INK)
    cards = [("采用单周期架构", "不要求实现流水线", TEAL,
              "说明「用哪种做法」这一层，本来是有得选的"),
             ("模块划分与内部实现", "由小组自行确定", NAVY,
              "这是全部设计工作的入口"),
             ("符合指令基本语义", "x0=0、顺序 +4、分支跳转正确", TEAL,
              "这是唯一的验收标准")]
    for i, (t1, t2, col, note) in enumerate(cards):
        bx = 0.9 + i * 3.95
        rect(s, bx, 2.35, 3.6, 2.35, fill=WHITE, line=RGBColor(0xDD, 0xE2, 0xE8), radius=True)
        rect(s, bx, 2.35, 3.6, 0.075, fill=col)
        text(s, bx + 0.3, 2.62, 3.0, 0.4, t1, size=16, bold=True, color=INK)
        text(s, bx + 0.3, 3.02, 3.0, 0.4, t2, size=14, color=col, bold=True)
        text(s, bx + 0.3, 3.55, 3.0, 0.9, note, size=12, color=GRAY, line_spacing=1.3)
    rect(s, 0.9, 5.05, 11.55, 1.35, fill=RGBColor(0xEC, 0xF2, 0xFA), line=None, radius=True)
    text(s, 1.2, 5.26, 11.0, 1.0,
         ["任务书只规定了「结果必须是什么」，没有规定「用什么电路得到它」。",
          "所以真正的工作不是「套一套现成架构」，而是从指令语义推出一条数据通路，并对每个分叉点做出可解释的选择。"],
         size=14, color=NAVY, line_spacing=1.45)


def s04_principle(prs):
    s = new_slide(prs)
    header(s, "02 整体架构", "一个周期 = 一条指令：把「算」和「存」分开看", 4)
    for i, (ttl, col, body_lines) in enumerate([
        ("组合逻辑负责「算」", TEAL,
         ["取指 · 译码 · 读寄存器 · ALU · 读内存 · 分支比较",
          "全部由组合逻辑完成，不等时钟 —— 输入一变，输出跟着变。"]),
        ("上升沿只负责「存」", NAVY,
         ["全设计只有三处时序元件：",
          "PC 更新 ／ 寄存器堆写入 ／ 数据存储器写入"]),
    ]):
        bx = 0.9 + i * 6.2
        rect(s, bx, 1.52, 5.85, 1.72, fill=LIGHT, line=None, radius=True)
        text(s, bx + 0.28, 1.68, 5.3, 0.4, ttl, size=17, bold=True, color=col)
        text(s, bx + 0.28, 2.14, 5.3, 0.95, body_lines, size=12.5, color=INK,
             line_spacing=1.4)
    # 时间轴
    rect(s, 0.9, 3.95, 11.55, 0.055, fill=RGBColor(0xD5, 0xDB, 0xE2))
    marks = [(0.9, "0 ns", "沿：锁住上一条"), (3.4, "1 ns", "IMEM 出指令"),
             (5.4, "2 ns", "译码出控制"), (7.4, "3 ns", "ALU 出结果"),
             (10.1, "9.9 ns", "全部稳定"), (12.0, "10 ns", "沿：锁住本条")]
    for x, t, d in marks:
        rect(s, x, 3.86, 0.09, 0.24, fill=NAVY if "沿" in d else TEAL)
        text(s, x - 0.35, 4.22, 1.5, 0.3, t, size=11.5, bold=True, color=INK)
        text(s, x - 0.45, 4.52, 1.75, 0.5, d, size=10.5, color=GRAY, line_spacing=1.2)
    rect(s, 0.9, 5.45, 11.55, 0.9, fill=RGBColor(0xEC, 0xF2, 0xFA), line=None, radius=True)
    text(s, 1.2, 5.63, 11.0, 0.6,
         "结论：周期长度由最慢的一条路径（lw）决定；沿做的事只是「抄」，所以再多也能同时发生。",
         size=14, color=NAVY)


def s05_arch(prs):
    s = new_slide(prs)
    header(s, "02 整体架构", "九个模块，落在一条组合路径的五个区段上", 5)
    cols = [("① 取指", NAVY, ["PC", "IMEM"]),
            ("② 译码", TEAL, ["DECODER", "IMM_GEN"]),
            ("③ 读寄存器", NAVY, ["REGFILE"]),
            ("④ 执行", TEAL, ["ALU", "BRANCH_UNIT"]),
            ("⑤ 访存 / 写回", NAVY, ["DMEM"])]
    cw, gap, top = 2.14, 0.24, 1.82
    for i, (stage, col, mods) in enumerate(cols):
        bx = 0.78 + i * (cw + gap)
        rect(s, bx, top, cw, 2.72, fill=WHITE, line=RGBColor(0xDD, 0xE2, 0xE8), radius=True)
        rect(s, bx, top, cw, 0.44, fill=col, radius=False)
        text(s, bx, top + 0.09, cw, 0.3, stage, size=11.5, bold=True, color=WHITE,
             align=PP_ALIGN.CENTER)
        for j, m in enumerate(mods):
            my = top + 0.68 + j * 0.92
            rect(s, bx + 0.18, my, cw - 0.36, 0.68, fill=RGBColor(0xF4, 0xF7, 0xFB),
                 line=col, radius=True)
            text(s, bx + 0.18, my + 0.17, cw - 0.36, 0.34, m, size=11.5, bold=True,
                 color=col, align=PP_ALIGN.CENTER)
        if i:
            arrow(s, bx - gap + 0.02, top + 1.28, bx - 0.04, top + 1.28, color=NAVY)
    # 说明条
    rect(s, 0.78, 4.76, 11.72, 0.98, fill=RGBColor(0xEC, 0xF2, 0xFA), line=None, radius=True)
    text(s, 1.02, 4.90, 11.3, 0.72,
         ["第 9 个模块 cpu_top 就是这张图本身：只做例化与连线，不含任何运算逻辑。",
          "回路只有两条 —— wdata 写回 REGFILE、pc_next 回灌 PC，其余全部单向向前。"],
         size=11.5, color=NAVY, line_spacing=1.35)
    # 控制信号带
    rect(s, 0.78, 5.88, 11.72, 0.62, fill=WHITE, line=NAVY, radius=True)
    text(s, 1.02, 6.03, 11.3, 0.34,
         "DECODER 输出 8 根控制信号 → reg_we · mem_we · wb_sel · imm_sel · alu_op · alu_b_sel · branch_op · jump",
         size=11.5, color=NAVY)


def s06_ports(prs):
    s = new_slide(prs)
    header(s, "02 整体架构", "顶层只暴露 9 个端口，三条裁决先冻结接口", 6)
    rows = [["clk / rst_n", "时钟 10 ns ／ 异步低有效复位"],
            ["pc / instr", "当前指令地址与机器码"],
            ["alu_y", "ALU 输出（结果，或访存 / 跳转地址）"],
            ["mem_we · mem_addr", "数据存储器写使能、访存地址"],
            ["mem_wdata · mem_rdata", "写入数据 / 读出数据"]]
    table(s, 0.9, 1.62, 6.1, ["端口", "含义"], rows, col_w=[2.9, 3.2], fs=10.5, row_h=0.47)
    text(s, 0.9, 4.72, 6.1, 0.4, "为什么要把观测点收敛在顶层？", size=14, bold=True, color=NAVY)
    text(s, 0.9, 5.12, 6.1, 1.6,
         ["测试平台可以完全不关心内部结构，只看「这一拍 PC 是多少、指令是什么、有没有写内存」。",
          "于是 5 个程序级测试能复用同一套判据。"],
         size=12.5, color=GRAY, line_spacing=1.4)
    # 右：三条裁决
    dec = [("wb_sel 必须 2 位", "00 ALU / 01 MEM / 10 PC+4", "架构约束，不可改"),
           ("不单独设 alu_ctrl", "alu_op 由 decoder 直接出", "实现选择，可改"),
           ("rst_n 低有效异步", "存储器上升沿写", "工程约定，与语义无关")]
    text(s, 7.3, 1.62, 5.2, 0.4, "三条关键裁决", size=14, bold=True, color=NAVY)
    for i, (t1, t2, t3) in enumerate(dec):
        by = 2.05 + i * 1.32
        rect(s, 7.3, by, 5.15, 1.12, fill=WHITE, line=RGBColor(0xDD, 0xE2, 0xE8), radius=True)
        text(s, 7.52, by + 0.12, 4.7, 0.32, t1, size=13, bold=True, color=INK)
        text(s, 7.52, by + 0.46, 4.7, 0.28, t2, size=11, color=TEAL)
        text(s, 7.52, by + 0.76, 4.7, 0.26, t3, size=10, color=GRAY)


def s07_instr(prs):
    s = new_slide(prs)
    header(s, "03 指令与控制逻辑", "十条指令，其实只有五种格式、六种动作", 7)
    rows = [["R", "add / sub / and / or", "rd = rs1 op rs2", "写寄存器"],
            ["I", "addi", "rd = rs1 + imm", "写寄存器"],
            ["I", "lw", "rd = Mem[rs1 + imm]", "写寄存器 · 读内存"],
            ["S", "sw", "Mem[rs1 + imm] = rs2", "写内存"],
            ["B", "beq / bne", "if (…) PC += imm", "改 PC"],
            ["J", "jal", "rd = PC+4; PC += imm", "写寄存器 · 改 PC"]]
    table(s, 0.9, 1.65, 7.4, ["格式", "指令", "语义", "附带动作"], rows,
          col_w=[0.9, 2.6, 2.6, 1.3], fs=11.5, row_h=0.5)
    text(s, 0.9, 5.25, 7.4, 0.5,
         "格式差异只落在两件事上：立即数在指令里的位置，以及这条指令写不写回。",
         size=12.5, color=GRAY, line_spacing=1.4)
    # 右侧要点
    rect(s, 8.65, 1.65, 3.85, 1.55, fill=RGBColor(0xEC, 0xF2, 0xFA), line=None, radius=True)
    text(s, 8.9, 1.82, 3.4, 0.35, "只有 sw 会写内存", size=13, bold=True, color=NAVY)
    text(s, 8.9, 2.18, 3.4, 0.85, "mem_we 全程只有它拉高 —— 波形上一眼就能验。",
         size=11.5, color=INK, line_spacing=1.35)
    rect(s, 8.65, 3.35, 3.85, 1.55, fill=RGBColor(0xFD, 0xF4, 0xE6), line=None, radius=True)
    text(s, 8.9, 3.52, 3.4, 0.35, "jal 要同时做两件事", size=13, bold=True, color=AMBER)
    text(s, 8.9, 3.88, 3.4, 0.9, "写回 PC+4，同时跳到 pc+imm。两个数不在同一根线上。",
         size=11.5, color=INK, line_spacing=1.35)
    rect(s, 8.65, 5.05, 3.85, 1.35, fill=RGBColor(0xEF, 0xF6, 0xF3), line=None, radius=True)
    text(s, 8.9, 5.2, 3.4, 0.35, "add 与 sub 靠 funct7 区分", size=13, bold=True, color=TEAL)
    text(s, 8.9, 5.56, 3.4, 0.7, "两者 funct3 都是 000，只能看 funct7 是 0100000 还是 0000000。",
         size=11.5, color=INK, line_spacing=1.35)


def s08_truth(prs):
    s = new_slide(prs)
    header(s, "03 指令与控制逻辑", "控制信号真值表 —— 全设计信息密度最高的一页", 8)
    rows = [["add", "1", "0", "00", "00", "000", "0", "00", "0"],
            ["sub", "1", "0", "00", "00", "001", "0", "00", "0"],
            ["and", "1", "0", "00", "00", "010", "0", "00", "0"],
            ["or", "1", "0", "00", "00", "011", "0", "00", "0"],
            ["addi", "1", "0", "00", "00", "000", "1", "00", "0"],
            ["lw", "1", "0", "01", "00", "000", "1", "00", "0"],
            ["sw", "0", "1", "00", "01", "000", "1", "00", "0"],
            ["beq", "0", "0", "—", "10", "000", "1", "01", "0"],
            ["bne", "0", "0", "—", "10", "000", "1", "10", "0"],
            ["jal", "1", "0", "10", "11", "000", "1", "00", "1"]]
    hl = {(1, 5), (2, 5), (3, 5), (4, 5), (7, 2), (10, 3), (10, 8)}
    table(s, 0.75, 1.58, 8.0,
          ["指令", "reg_we", "mem_we", "wb_sel", "imm_sel", "alu_op", "alu_b_sel", "branch_op", "jump"],
          rows, col_w=[1.05, 0.85, 0.85, 0.85, 0.85, 0.8, 0.95, 0.95, 0.65],
          fs=10.5, row_h=0.37, highlight=hl)
    # 右侧说明
    notes = [("reg_we", "sw / beq / bne 不写寄存器"),
             ("mem_we", "十条里只有 sw 是 1"),
             ("wb_sel", "00 ALU · 01 内存 · 10 PC+4"),
             ("imm_sel", "00 I · 01 S · 10 B · 11 J"),
             ("alu_b_sel", "0 取 rs2 · 1 取立即数")]
    for i, (k, v) in enumerate(notes):
        by = 1.62 + i * 0.72
        text(s, 9.05, by, 1.25, 0.3, k, size=10.5, bold=True, color=NAVY, font=MONO)
        text(s, 10.32, by, 2.3, 0.55, v, size=10, color=GRAY, line_spacing=1.2)
    rect(s, 9.0, 5.42, 3.65, 1.15, fill=RGBColor(0xFD, 0xF4, 0xE6), line=None, radius=True)
    text(s, 9.2, 5.55, 3.3, 0.9,
         ["两处「看着像无关、其实是硬要求」：",
          "分支/跳转的 alu_op 必须 000、alu_b_sel 必须 1"],
         size=10, color=AMBER, line_spacing=1.3)


def s09_decoder(prs):
    s = new_slide(prs)
    header(s, "04 模块设计要点", "decoder：先给安全值，再按 opcode 覆盖", 9)
    code_panel(s, 0.85, 1.60, 6.6, 4.62, [
        "always @(*) begin",
        "    // 默认：安全值（非法指令也落在这里）",
        "    reg_we = 0; mem_we = 0; wb_sel = 2'b00;",
        "    imm_sel = 2'b00; alu_op = 3'b000;",
        "    alu_b_sel = 0; branch_op = 2'b00; jump = 0;",
        "",
        "    case (opcode)",
        "        7'b0010011: if (funct3 == 3'b000)      // addi",
        "            begin reg_we = 1; alu_b_sel = 1; end",
        "",
        "        7'b0110011: begin                     // R 型",
        "            reg_we = 1;",
        "            case (funct3)",
        "                3'b000: alu_op = (funct7 == 7'b0100000)",
        "                                 ? 3'b001 : 3'b000;",
        "                3'b111: alu_op = 3'b010;      // and",
        "                3'b110: alu_op = 3'b011;      // or",
        "            endcase",
        "        end",
        "    endcase",
        "end",
    ], fs=11.0)
    bullets(s, 7.85, 1.78, 4.85, [
        ("纯组合，没有时钟", "控制信号只依赖指令本身，不依赖运行期数据"),
        ("两个好处", "非法指令自然落回安全值；分支写全，不会推断出锁存器"),
        ("唯一要看 funct7 的地方", "add 与 sub 的 funct3 都是 000"),
    ], size=14, gap=0.95)


def s10_immgen(prs):
    s = new_slide(prs)
    header(s, "04 模块设计要点", "imm_gen：四种格式，B / J 型的位是打乱的", 10)
    rows = [["I", "addi / lw", "[31:20]", "连续，直接截取"],
            ["S", "sw", "[31:25] + [11:7]", "劈成两段"],
            ["B", "beq / bne", "[31] [7] [30:25] [11:8] + 0", "四段 + 补一个 0"],
            ["J", "jal", "[31] [19:12] [20] [30:21] + 0", "四段 + 补一个 0"]]
    table(s, 0.9, 1.65, 7.1, ["格式", "指令", "立即数在指令中的位置", "特点"],
          rows, col_w=[0.9, 2.0, 2.9, 1.3], fs=11, row_h=0.52)
    text(s, 0.9, 4.32, 7.1, 0.4, "为什么每条都要补一个 0？", size=14, bold=True, color=AMBER)
    text(s, 0.9, 4.70, 7.1, 1.5,
         ["分支与跳转目标永远 2 字节对齐，最低位恒为 0，编码时干脆不存，解码时必须补回。",
          "漏掉这个 0，跳转目标整体偏 1 字节，PC 直接跑飞。"],
         size=12.5, color=INK, line_spacing=1.45)
    code_panel(s, 8.3, 1.65, 4.2, 2.05, [
        "// B 型",
        "{ {19{instr[31]}}, instr[31], instr[7],",
        "  instr[30:25], instr[11:8], 1'b0 }",
        "",
        "// J 型",
        "{ {11{instr[31]}}, instr[31], instr[19:12],",
        "  instr[20], instr[30:21], 1'b0 }",
    ], fs=9.5)
    rect(s, 8.3, 3.95, 4.2, 2.3, fill=RGBColor(0xEF, 0xF6, 0xF3), line=None, radius=True)
    text(s, 8.55, 4.12, 3.7, 0.35, "符号扩展不能省", size=13, bold=True, color=TEAL)
    text(s, 8.55, 4.50, 3.7, 1.6,
         ["高位统一复制 instr[31]，保证立即数是有符号的。",
          "addi x5, x0, -1 必须得到 0xFFFFFFFF，而不是 0x00000FFF。"],
         size=11.5, color=INK, line_spacing=1.4)


def s11_regfile(prs):
    s = new_slide(prs)
    header(s, "04 模块设计要点", "regfile：为什么两个读口、一个写口", 11)
    rows = [["add / sub / and / or", "2", "1"],
            ["addi", "1", "1"],
            ["lw", "1", "1"],
            ["sw", "2", "0"],
            ["beq / bne", "2", "0"],
            ["jal", "0", "1"],
            ["最大值", "2", "1"]]
    table(s, 0.9, 1.65, 5.5, ["指令", "同时读", "同时写"], rows,
          col_w=[3.3, 1.1, 1.1], fs=11, row_h=0.42, highlight={(7, 1), (7, 2)})
    text(s, 0.9, 5.12, 5.5, 0.5, "端口数 = 所有指令里「同一拍最多访问几次」",
         size=13, bold=True, color=NAVY)
    rect(s, 6.85, 1.65, 5.6, 1.68, fill=RGBColor(0xEC, 0xF2, 0xFA), line=None, radius=True)
    text(s, 7.1, 1.82, 5.1, 0.35, "为什么不能只留 1 个读口、读两次？", size=13, bold=True, color=NAVY)
    text(s, 7.1, 2.20, 5.1, 1.05,
         ["因为这是单周期：ALU 的 A、B 两个口必须同一时刻都有值。",
          "分两拍读就退化成多周期架构，整个设计的立论就没了。"],
         size=12, color=INK, line_spacing=1.4)
    rect(s, 6.85, 3.52, 5.6, 1.28, fill=RGBColor(0xFD, 0xF4, 0xE6), line=None, radius=True)
    text(s, 7.1, 3.66, 5.1, 0.35, "写口为什么不多加一个？", size=13, bold=True, color=AMBER)
    text(s, 7.1, 4.04, 5.1, 0.7, "没有指令需要；而写口远比读口贵 —— 读口只是个 32 选 1 的选择器",
         size=11.5, color=INK, line_spacing=1.35)
    rect(s, 6.85, 5.00, 5.6, 0.88, fill=RGBColor(0xEF, 0xF6, 0xF3), line=None, radius=True)
    text(s, 7.1, 5.16, 5.1, 0.7, "x0 双保护：读 rs==0 返回 0，写 rd==0 丢弃。缺一不可。",
         size=11.5, color=TEAL, line_spacing=1.3)


def s12_mux(prs):
    s = new_slide(prs)
    header(s, "04 模块设计要点", "顶层只有三处选择，但每一处都要能讲清", 12)
    code_panel(s, 0.85, 1.82, 7.3, 2.45, [
        "// ① A 口：分支/跳转时接 pc",
        "assign alu_a = (jump || (branch_op != 2'b00))",
        "              ? pc_i : rs1_data;",
        "",
        "// ② B 口：R 型取 rs2，其余取立即数",
        "assign alu_b = alu_b_sel ? imm : rs2_data;",
        "",
        "// ③ 写回三选一：ALU / 内存读出 / PC+4",
        "assign wdata = (wb_sel == 2'b01) ? mem_rdata_i :",
        "               (wb_sel == 2'b10) ? pc_plus4   : alu_y_i;",
    ], fs=12)
    cards = [("① alu_a", "复用一个加法器", "分支/跳转要算 pc+imm，交给现成 ALU，省一整个专用加法器", TEAL),
             ("② alu_b", "操作数在哪", "R 型在寄存器里；addi/lw/sw/分支 在指令里", NAVY),
             ("③ wdata", "唯一无法回避的三选一", "lw 要写回内存值，jal 要写回 PC+4，都不在 ALU 输出上", AMBER)]
    for i, (k, t1, t2, col) in enumerate(cards):
        by = 1.82 + i * 1.16
        rect(s, 8.5, by, 3.95, 1.02, fill=WHITE, line=RGBColor(0xDD, 0xE2, 0xE8), radius=True)
        rect(s, 8.5, by, 0.075, 1.02, fill=col)
        text(s, 8.72, by + 0.10, 3.5, 0.3, k + "   " + t1, size=12, bold=True, color=col)
        text(s, 8.72, by + 0.44, 3.55, 0.55, t2, size=10, color=GRAY, line_spacing=1.25)
    rect(s, 0.85, 4.88, 7.3, 1.38, fill=RGBColor(0xEC, 0xF2, 0xFA), line=None, radius=True)
    text(s, 1.05, 5.10, 6.9, 0.9,
         ["pc_sel 刻意不放 decoder：",
          "由 jump | branch_taken 在顶层相或 —— 控制信号因此只依赖指令，不依赖运行期数据。"],
         size=11.5, color=NAVY, line_spacing=1.35)


def s13_verify(prs):
    s = new_slide(prs)
    header(s, "05 验证与结果", "三层验证：从下往上收敛，错不会带进上一层", 13)
    layers = [("第一层", "单元级", "8 个模块各配一个 tb", "给定输入，比对输出", TEAL),
              ("第二层", "程序级", "5 组程序灌进整机", "跑完比对寄存器与内存", NAVY),
              ("第三层", "波形", "VCD 渲染成图", "定位「哪一拍开始不对」", GRAY)]
    for i, (lv, nm, d1, d2, col) in enumerate(layers):
        bx = 0.9 + i * 3.95
        rect(s, bx, 1.75, 3.6, 2.55, fill=WHITE, line=RGBColor(0xDD, 0xE2, 0xE8), radius=True)
        rect(s, bx, 1.75, 3.6, 0.08, fill=col)
        text(s, bx + 0.3, 1.98, 3.0, 0.3, lv, size=11, color=col, bold=True)
        text(s, bx + 0.3, 2.28, 3.0, 0.42, nm, size=21, bold=True, color=INK)
        text(s, bx + 0.3, 2.88, 3.0, 0.35, d1, size=12, color=INK)
        text(s, bx + 0.3, 3.25, 3.0, 0.8, d2, size=11.5, color=GRAY, line_spacing=1.3)
    text(s, 0.9, 4.62, 11.4, 0.42, "三层之间是「下往上收敛」，不是「三选一」",
         size=14, bold=True, color=NAVY)
    text(s, 0.9, 5.02, 11.4, 1.3,
         ["波形不是第一道判据，而是出问题之后的定位工具：判对错靠第二层的自动 PASS / FAIL，",
          "只有某条判据失败，才进波形去找「从哪一拍开始不对、哪个信号先不对」。",
          "第 14~16 页的三张波形，作用是「让人相信这些结论确实发生过」。"],
         size=12.5, color=INK, line_spacing=1.5)


def s_wave(prs, idx, kicker, title, img, points, note):
    s = new_slide(prs)
    header(s, kicker, title, idx)
    top = 1.45
    pic = s.shapes.add_picture(os.path.join(ROOT, img), Inches(0.75), Inches(top),
                               width=Inches(11.83))
    # 图片过高则按高度收，并水平居中
    max_h = Inches(4.45)
    if pic.height > max_h:
        ratio = max_h / pic.height
        pic.height = int(pic.height * ratio)
        pic.width = int(pic.width * ratio)
        pic.left = int((W - pic.width) / 2)
    py = top + pic.height / 914400 + 0.05
    text(s, 0.8, py, 11.7, 0.32, note, size=10, color=GRAY, align=PP_ALIGN.CENTER)
    texts = "   ".join("· " + p for p in points)
    text(s, 0.85, 6.42, 11.6, 0.35, texts, size=11, color=NAVY)
    return s


def s14_w3(prs):
    s_wave(prs, 14, "05 验证与结果",
           "证据一：bne 让 PC 绕圈，累加器肉眼可见",
           "waveforms/fig02_w3.png",
           ["pc 在 0x0C / 0x10 / 0x14 之间循环", "到达 0x14 不加 4 而是跳回", "alu_y 上累加值逐轮增长"],
           "w3_sum 程序 120~180 ns 段（6 个周期）；每到 bne 所在拍（0x14），下一拍 pc 回到 0x0C")


def s15_ctrl(prs):
    s_wave(prs, 15, "05 验证与结果",
           "证据二：指令一变，控制信号跟着变",
           "waveforms/fig03_ctrl.png",
           ["reg_we 在 sw 段拉低、lw 段恢复", "wb_sel 只在 lw 那一拍变 1", "imm_sel 在 R 型为 0、sw 为 1"],
           "w4_full 程序 125~205 ns 段；alu_op 依次 3→1→0，reg_we 在 sw 段掉 0，wb_sel 在 lw 那一拍变 1")


def s16_jal(prs):
    s_wave(prs, 16, "05 验证与结果",
           "证据三：jal 的两个数同时存在，才逼出 2 位 wb_sel",
           "waveforms/fig04_jal.png",
           ["alu_y = 0x5C，是跳转目标", "写回值 = 0x54，是 PC+4", "wb_sel = 2 选中后者写入 x11"],
           "w4_full 程序 262~298 ns 段；pc=0x50 那一拍，alu_y=0x5C 与 wdata=0x54 同时存在")


def s17_result(prs):
    s = new_slide(prs)
    header(s, "05 验证与结果", "13 / 13 全过，两条工具链结果一致", 17)
    a = [["tb_pc", "PASS"], ["tb_imem", "PASS"], ["tb_dmem", "PASS"],
         ["tb_regfile", "PASS"], ["tb_alu", "PASS"], ["tb_branch_unit", "PASS"],
         ["tb_imm_gen", "PASS"]]
    b = [["tb_decoder", "PASS"], ["tb_cpu_top", "PASS"], ["tb_cpu_w3_sum", "PASS"],
         ["tb_cpu_w4_all", "PASS"], ["tb_cpu_w4_jal", "PASS"], ["tb_cpu_w4_full", "PASS"],
         ["合计", "13 / 13"]]
    table(s, 0.9, 1.62, 5.6, ["测试平台", "结果"], a, col_w=[3.6, 1.6], fs=10, row_h=0.34)
    table(s, 6.9, 1.62, 5.6, ["测试平台", "结果"], b, col_w=[3.6, 1.6], fs=10, row_h=0.34)
    text(s, 0.9, 4.50, 11.4, 0.35, "Icarus Verilog 14.0 与 Vivado 2026.1 xsim 双路一致",
         size=12.5, color=TEAL, bold=True)
    # 踩坑
    text(s, 0.9, 4.98, 11.4, 0.35, "顺带说三个真踩过的坑", size=13, bold=True, color=AMBER)
    pits = [("$readmemh 读不到会静默填 0", "路径基准是 xsim 工作目录"),
            ("给 imem 读加时钟 → 单周期不成立", "读必须组合"),
            ("GUI 勾了 Copy sources → 两份 .v", "改用 Tcl add_files")]
    for i, (t1, t2) in enumerate(pits):
        bx = 0.9 + i * 3.95
        rect(s, bx, 5.38, 3.6, 0.98, fill=RGBColor(0xFD, 0xF4, 0xE6), line=None, radius=True)
        text(s, bx + 0.2, 5.49, 3.25, 0.35, t1, size=10.5, bold=True, color=AMBER)
        text(s, bx + 0.2, 5.85, 3.25, 0.35, t2, size=10, color=GRAY)


def s18_team(prs):
    s = new_slide(prs)
    header(s, "06 分工与计划", "14 人：9 硬件 + 4 软件 + 1 文档", 18)
    text(s, 0.9, 1.36, 11.6, 0.34,
         "本周共性：硬件按 interface.md 的端口从零写一遍，自写 ≥5 用例激励自证；"
         "软件不重写，认领现成程序，逐拍讲清信号来龙去脉。",
         size=9.5, color=GRAY)
    rows = [
        ["01", "pc.v　程序计数器", "激励含复位中途拉低、半拍时序", "加 stall / halt，配顶层停机"],
        ["02", "imem.v　指令存储器", "激励含越界取指，应读到 nop", "自加载 hex，去掉 tb 层次引用"],
        ["03", "decoder.v　主译码器", "10 条指令 × 8 个控制信号逐条比对", "扩展 lui / auipc"],
        ["04", "imm_gen.v　立即数生成", "I / S / B / J 四型，含负数与极值", "支持 U 型，覆盖全 32 位"],
        ["05", "regfile.v　寄存器堆", "x0 读写双保护、两读口独立", "写后直通，减轻读依赖"],
        ["06", "alu.v　算术逻辑单元", "加减与或、溢出回绕、非法 op", "扩展 slt / sll / srl"],
        ["07", "branch_unit.v　分支比较", "四态 × 相等/不等 全覆盖", "扩展 blt / bge"],
        ["08", "dmem.v　数据存储器", "写使能、同址覆盖、邻字不串", "加字节写使能 sb / sh"],
        ["09", "cpu_top.v　顶层集成", "全组端口核对表，签字冻结契约", "加 halt，治程序跑完空转"],
        ["10", "软件 · 运算通路", "addi / add / sub / and / or 跑通判读", "边界程序：溢出、全 1、负数"],
        ["11", "软件 · 访存通路", "lw / sw 地址计算与写后回读", "非对齐、地址回卷、同址覆盖"],
        ["12", "软件 · 控制流", "beq / bne / jal 命中与不命中", "嵌套分支、双向跳转"],
        ["13", "软件 · 全指令回归", "10 条组合程序，双工具链结果一致", "自动回归脚本，一键出结论"],
        ["14", "文档与交付", "补名单组号、重打交付包", "报告补实测数据与优化结论"],
    ]
    table(s, 0.9, 1.78, 11.65,
          ["#", "角色（文件）", "本周：认领与自证", "下周：优化方向"],
          rows, col_w=[0.55, 3.05, 4.55, 3.5], fs=9, row_h=0.288)
    text(s, 0.9, 6.42, 11.6, 0.34,
         "切法　—　硬件按文件：9 个 .v 各一个 owner，权限边界清楚；"
         "软件按数据通路：4 条通路盖住 10 条指令，不重不漏。",
         size=9.5, color=NAVY, bold=True)


def build():
    prs = Presentation()
    prs.slide_width, prs.slide_height = W, H
    s01_cover(prs)
    s02_agenda(prs)
    s03_task(prs)
    s04_principle(prs)
    s05_arch(prs)
    s06_ports(prs)
    s07_instr(prs)
    s08_truth(prs)
    s09_decoder(prs)
    s10_immgen(prs)
    s11_regfile(prs)
    s12_mux(prs)
    s13_verify(prs)
    s14_w3(prs)
    s15_ctrl(prs)
    s16_jal(prs)
    s17_result(prs)
    s18_team(prs)
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    prs.save(OUT)
    print("saved:", OUT, "slides:", len(prs.slides))


if __name__ == "__main__":
    build()
