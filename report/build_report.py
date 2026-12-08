#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
build_report.py —— 生成《RISC-V 单周期 CPU 设计 实验报告》.docx

结构严格对应任务书第一节「报告与汇报内容」：
    整体架构 / 实现的指令 / 主要模块与控制逻辑 / 成员分工

由 Word COM 另行导出 PDF（见 build_pdf.ps1）。
"""

import os

from docx import Document
from docx.enum.section import WD_SECTION
from docx.enum.table import WD_TABLE_ALIGNMENT
from docx.enum.text import WD_ALIGN_PARAGRAPH, WD_LINE_SPACING
from docx.oxml import OxmlElement
from docx.oxml.ns import qn
from docx.shared import Cm, Pt, RGBColor

BASE = os.path.dirname(os.path.abspath(__file__))
# 波形图可能和脚本同目录，也可能在 vivado/ 下（交付包布局），自动选存在的那个
ROOT = BASE if os.path.isdir(os.path.join(BASE, "waveforms")) else os.path.join(BASE, "vivado")
OUT_DOCX = os.path.join(BASE, "期末报告_v2.docx")

CN_BODY = "宋体"
CN_HEAD = "微软雅黑"
MONO = "Consolas"
ACCENT = RGBColor(0x12, 0x3F, 0x7C)


# --------------------------------------------------------------------------
# 基础排版工具
# --------------------------------------------------------------------------
def set_run_font(run, cn=CN_BODY, en=None, size=None, bold=None, color=None):
    en = en or cn
    run.font.name = en
    run._element.rPr.rFonts.set(qn("w:eastAsia"), cn)
    if size is not None:
        run.font.size = Pt(size)
    if bold is not None:
        run.font.bold = bold
    if color is not None:
        run.font.color.rgb = color


def body(doc, text, size=12, indent=True, space_after=6, line=1.5, align=None):
    p = doc.add_paragraph()
    pf = p.paragraph_format
    pf.space_after = Pt(space_after)
    pf.line_spacing = line
    if indent:
        pf.first_line_indent = Pt(size * 2)
    if align is not None:
        p.alignment = align
    set_run_font(p.add_run(text), size=size)
    return p


def heading(doc, text, level=1):
    sizes = {1: 16, 2: 14, 3: 12.5}
    p = doc.add_paragraph()
    pf = p.paragraph_format
    pf.space_before = Pt(16 if level == 1 else 10)
    pf.space_after = Pt(8 if level == 1 else 6)
    pf.keep_with_next = True
    set_run_font(p.add_run(text), cn=CN_HEAD, en=CN_HEAD,
                 size=sizes.get(level, 12), bold=True, color=ACCENT)
    # 让标题进导航窗格
    p.style = doc.styles["Heading %d" % min(level, 3)]
    for r in p.runs:
        set_run_font(r, cn=CN_HEAD, en=CN_HEAD, size=sizes.get(level, 12),
                     bold=True, color=ACCENT)
    return p


def caption(doc, text):
    p = doc.add_paragraph()
    p.alignment = WD_ALIGN_PARAGRAPH.CENTER
    p.paragraph_format.space_before = Pt(3)
    p.paragraph_format.space_after = Pt(10)
    set_run_font(p.add_run(text), size=9.5, color=RGBColor(0x55, 0x55, 0x55))


def figure(doc, rel_path, cap, width_cm=16.0):
    path = os.path.join(ROOT, rel_path)
    p = doc.add_paragraph()
    p.alignment = WD_ALIGN_PARAGRAPH.CENTER
    p.paragraph_format.space_before = Pt(8)
    p.paragraph_format.space_after = Pt(2)
    p.paragraph_format.keep_with_next = True
    p.add_run().add_picture(path, width=Cm(width_cm))
    caption(doc, cap)


def code_block(doc, text, size=8.8):
    for line in text.rstrip("\n").split("\n"):
        p = doc.add_paragraph()
        pf = p.paragraph_format
        pf.space_before = Pt(0)
        pf.space_after = Pt(0)
        pf.line_spacing = 1.0
        pf.left_indent = Cm(0.6)
        r = p.add_run(line if line else " ")
        set_run_font(r, cn=MONO, en=MONO, size=size)
        shd = OxmlElement("w:shd")
        shd.set(qn("w:fill"), "F4F6F8")
        p._p.get_or_add_pPr().append(shd)
    doc.add_paragraph().paragraph_format.space_after = Pt(2)


def table(doc, headers, rows, widths=None, font_size=9.5, header_fill="123F7C"):
    t = doc.add_table(rows=1, cols=len(headers))
    t.style = "Table Grid"
    t.alignment = WD_TABLE_ALIGNMENT.CENTER
    t.autofit = True

    hdr = t.rows[0].cells
    for i, h in enumerate(headers):
        hdr[i].text = ""
        p = hdr[i].paragraphs[0]
        p.alignment = WD_ALIGN_PARAGRAPH.CENTER
        p.paragraph_format.space_after = Pt(2)
        r = p.add_run(h)
        set_run_font(r, cn=CN_HEAD, en=CN_HEAD, size=font_size, bold=True,
                     color=RGBColor(0xFF, 0xFF, 0xFF))
        shd = OxmlElement("w:shd")
        shd.set(qn("w:fill"), header_fill)
        hdr[i]._tc.get_or_add_tcPr().append(shd)

    for row in rows:
        cells = t.add_row().cells
        for i, val in enumerate(row):
            cells[i].text = ""
            p = cells[i].paragraphs[0]
            p.paragraph_format.space_after = Pt(2)
            p.alignment = WD_ALIGN_PARAGRAPH.CENTER if i else WD_ALIGN_PARAGRAPH.LEFT
            r = p.add_run(str(val))
            mono = str(val).startswith("0x") or str(val).startswith("00") or \
                   all(c in "0123456789ABCDEFabcdefx" for c in str(val)) and len(str(val)) > 5
            set_run_font(r, cn=MONO if mono else CN_BODY,
                         en=MONO if mono else CN_BODY, size=font_size)

    if widths:
        for i, w in enumerate(widths):
            for row in t.rows:
                row.cells[i].width = Cm(w)
    doc.add_paragraph().paragraph_format.space_after = Pt(2)
    return t


def add_page_number_footer(section):
    p = section.footer.paragraphs[0]
    p.alignment = WD_ALIGN_PARAGRAPH.CENTER
    run = p.add_run()
    set_run_font(run, size=9)
    f1 = OxmlElement("w:fldChar"); f1.set(qn("w:fldCharType"), "begin")
    it = OxmlElement("w:instrText"); it.set(qn("xml:space"), "preserve"); it.text = "PAGE"
    f2 = OxmlElement("w:fldChar"); f2.set(qn("w:fldCharType"), "end")
    run._r.append(f1); run._r.append(it); run._r.append(f2)


# --------------------------------------------------------------------------
# 正文
# --------------------------------------------------------------------------
def build():
    doc = Document()

    sec = doc.sections[0]
    sec.page_width, sec.page_height = Cm(21.0), Cm(29.7)
    sec.top_margin = sec.bottom_margin = Cm(2.4)
    sec.left_margin = sec.right_margin = Cm(2.5)
    add_page_number_footer(sec)

    normal = doc.styles["Normal"]
    normal.font.name = CN_BODY
    normal.font.size = Pt(12)
    normal.element.rPr.rFonts.set(qn("w:eastAsia"), CN_BODY)

    # ---------------- 封面 ----------------
    for _ in range(4):
        doc.add_paragraph()

    p = doc.add_paragraph(); p.alignment = WD_ALIGN_PARAGRAPH.CENTER
    set_run_font(p.add_run("中山大学 · 数字电路实验"), cn=CN_HEAD, en=CN_HEAD,
                 size=15, color=RGBColor(0x44, 0x44, 0x44))

    p = doc.add_paragraph(); p.alignment = WD_ALIGN_PARAGRAPH.CENTER
    p.paragraph_format.space_before = Pt(30)
    set_run_font(p.add_run("期末大作业"), cn=CN_HEAD, en=CN_HEAD, size=18,
                 color=RGBColor(0x22, 0x22, 0x22))

    p = doc.add_paragraph(); p.alignment = WD_ALIGN_PARAGRAPH.CENTER
    p.paragraph_format.space_before = Pt(10)
    set_run_font(p.add_run("RISC-V 单周期 CPU 设计"), cn=CN_HEAD, en=CN_HEAD,
                 size=30, bold=True, color=ACCENT)

    p = doc.add_paragraph(); p.alignment = WD_ALIGN_PARAGRAPH.CENTER
    p.paragraph_format.space_before = Pt(18)
    set_run_font(p.add_run("实  验  报  告"), cn=CN_HEAD, en=CN_HEAD, size=20,
                 color=RGBColor(0x22, 0x22, 0x22))

    for _ in range(6):
        doc.add_paragraph()

    for label, val in [("组　　号", "【组号】"),
                       ("小组成员", "【共 14 人，名单见第七章】"),
                       ("指导教师", "【教师姓名】"),
                       ("完成日期", "2026 年 12 月")]:
        p = doc.add_paragraph(); p.alignment = WD_ALIGN_PARAGRAPH.CENTER
        p.paragraph_format.space_after = Pt(8)
        set_run_font(p.add_run("%s：%s" % (label, val)), cn=CN_HEAD, en=CN_HEAD, size=12)

    doc.add_page_break()

    # ---------------- 一、项目概述 ----------------
    heading(doc, "一、项目概述", 1)

    heading(doc, "1.1 任务要求", 2)
    body(doc, "本项目的任务是用 Verilog 实现一个能够执行指定 10 条 RISC-V 指令的 32 位单周期 CPU，"
              "完成 RTL 设计、模块集成、自主动手验证和功能仿真，并通过实验报告与课堂汇报说明设计过程与结果。")
    body(doc, "任务书对实现方式给出了三条明确边界：一是采用单周期 CPU 架构，不要求实现流水线；"
              "二是模块划分与内部实现方式由小组自行确定；三是 CPU 应符合所实现指令的基本语义，"
              "包括 x0 恒为 0、顺序执行时 PC 增加 4，以及分支和跳转指令对 PC 的正确更新。")
    body(doc, "值得强调的是第二条：任务书只规定了「结果必须是什么」，没有规定「用什么电路去得到它」。"
              "因此本次设计的核心工作并不是「选用某套现成架构」，而是从指令语义出发推出一条数据通路，"
              "并对每一个分叉点（谁来做加法、地址走哪根线、写回取哪个值）做出可解释的选择。")

    heading(doc, "1.2 完成情况", 2)
    body(doc, "截至提交，全部必做内容均已完成并通过可复现的回归验证，结果如下表。")
    table(doc,
          ["项目", "数量 / 结果", "说明"],
          [["RTL 模块", "9 个", "1 个顶层 + 8 个子模块，端口与接口契约逐字一致"],
           ["测试平台", "13 个", "8 个单元级 + 5 个程序级"],
           ["测试程序", "5 组", "W2 / W3 / W4 三类验收 + 汇编清单"],
           ["指令覆盖", "10 / 10", "R / I / S / B / J 五种格式全部覆盖"],
           ["回归结果", "13 / 13 PASS", "Icarus Verilog 14.0 与 Vivado 2026.1 xsim 双路一致"],
           ["波形证据", "5 张", "由 VCD 自动渲染，脚本可复现"]],
          widths=[3.5, 3.5, 9.0])

    # ---------------- 二、整体架构 ----------------
    heading(doc, "二、CPU 整体架构", 1)

    heading(doc, "2.1 单周期 CPU 的基本原理", 2)
    body(doc, "单周期 CPU 的含义是「一个时钟周期执行完一条指令」。理解这句话的关键，是把「算」和「存」"
              "这两类动作分开看：")
    body(doc, "组合逻辑负责「算」。取指、译码、读寄存器、ALU 运算、读内存、分支比较这六个动作全部由组合逻辑完成，"
              "它们不等待时钟，输入一变输出就跟着变。上升沿只负责「存」——把此刻已经算好的结果写进寄存器，"
              "一共只有三处：PC 更新、寄存器堆写入、数据存储器写入。")
    body(doc, "因此一个周期内部的真实图景是：0 ns 时钟沿把上一条指令的结果锁定，PC 随之改变；"
              "随后信号沿数据通路一级一级往后传递，经过取指、译码、读寄存器、运算、访存，"
              "在约 9 ns 时全部稳定；到 10 ns 下一个上升沿到来，把稳定值一次性锁进寄存器。"
              "这也解释了为什么周期长度必须由最慢的一条路径（lw，需要经过「地址加法 → 读内存 → 写回」三次串联）决定。")

    heading(doc, "2.2 模块划分与数据通路", 2)
    body(doc, "全设计共 9 个模块，其中 cpu_top 只做例化与连线，不含任何运算逻辑。"
              "这种划分的出发点是「一个模块对应一个可独立测试的功能单元」——每个子模块都配有独立的测试平台，"
              "集成前先单独验证，避免把错误带进顶层。")
    table(doc,
          ["序号", "模块", "职责", "是否含时序"],
          [["1", "pc", "程序计数器，异步低有效复位，上升沿装入 pc_next", "是"],
           ["2", "imem", "指令存储器，64×32 位，组合读", "否"],
           ["3", "decoder", "主译码器，输出 8 个控制信号", "否"],
           ["4", "imm_gen", "I / S / B / J 四种格式立即数生成", "否"],
           ["5", "regfile", "32×32 寄存器堆，两读一写", "写口"],
           ["6", "alu", "32 位算术逻辑单元，加 / 减 / 与 / 或", "否"],
           ["7", "branch_unit", "分支条件比较，beq / bne", "否"],
           ["8", "dmem", "数据存储器，64×32 位，组合读、上升沿写", "写口"],
           ["9", "cpu_top", "顶层集成：例化、连线、三处二选一", "否"]],
          widths=[1.6, 3.4, 9.6, 2.4])
    caption(doc, "表 2-1  模块划分")

    body(doc, "一条指令在数据通路上的流向可以概括为五段：取指（pc → imem → instr）、译码（instr → decoder / imm_gen）、"
              "读寄存器（instr[19:15] / instr[24:20] → regfile）、执行（alu → alu_y）、访存与写回（dmem → wdata → regfile）。"
              "需要特别说明的是：这五段并不是「五个时钟周期」，而是同一条组合路径上的五个区段，"
              "它们在同一个周期内先后完成，靠信号的自然传播串联起来。")
    body(doc, "顶层对外只暴露 9 个端口，其中 7 个是观测用输出。把观测点收敛在顶层，"
              "使得测试平台可以完全不关心内部结构，只看「这一拍 PC 是多少、指令是什么、ALU 算出什么、有没有写内存」，"
              "这也是后续所有程序级测试能够复用同一套判据的前提。")
    table(doc,
          ["端口", "方向", "位宽", "含义"],
          [["clk", "in", "1", "时钟，周期 10 ns"],
           ["rst_n", "in", "1", "异步复位，低有效"],
           ["pc", "out", "32", "当前指令地址"],
           ["instr", "out", "32", "当前指令机器码"],
           ["alu_y", "out", "32", "ALU 输出（运算结果，或访存/跳转地址）"],
           ["mem_we", "out", "1", "数据存储器写使能"],
           ["mem_addr", "out", "32", "数据存储器地址"],
           ["mem_wdata", "out", "32", "写入数据存储器的数据"],
           ["mem_rdata", "out", "32", "从数据存储器读出的数据"]],
          widths=[3.0, 1.6, 1.6, 9.8])
    caption(doc, "表 2-2  顶层接口（与 docs/interface.md §2.9 逐字一致）")

    heading(doc, "2.3 三条关键设计裁决", 2)
    body(doc, "设计过程中有三处分歧，最终结论及其性质如下表。区分「架构约束」与「实现选择」很重要："
              "前者改了就实现不了指令语义，后者改了只是换一种做法。")
    table(doc,
          ["议题", "结论", "性质"],
          [["写回选择信号 wb_sel 的位宽", "必须 2 位（00 ALU / 01 MEM / 10 PC+4）",
            "架构约束，不可改"],
           ["是否单独设 alu_ctrl 模块", "不设，由 decoder 直接输出 3 位 alu_op",
            "实现选择，可改"],
           ["复位极性与时序", "rst_n 低有效异步；存储器上升沿写",
            "工程约定，与指令语义无关"]],
          widths=[5.0, 7.2, 4.8])
    caption(doc, "表 2-3  三条设计裁决")
    body(doc, "第一条需要展开说明：jal 指令要求同时做两件事——把 PC+4 写入 rd，并把 PC 跳到 pc+imm。"
              "跳转目标由 ALU 算出，而返回值 PC+4 并不在 ALU 的输出上，两者必须由写回选择信号区分。"
              "若 wb_sel 只有 1 位，就只能表达「ALU 结果」与「内存数据」两种来源，jal 的写回值无处可取。"
              "因此 wb_sel 的位宽不是风格问题，而是被指令语义逼出来的。")

    # ---------------- 三、实现的指令 ----------------
    heading(doc, "三、实现的指令", 1)

    heading(doc, "3.1 十条指令与五种格式", 2)
    body(doc, "十条必做指令覆盖 R、I、S、B、J 五种格式。格式的差异集中体现在两处：立即数在指令中的位置，"
              "以及是否存在写回。前者决定了 imm_gen 的位切片方式，后者决定了 reg_we 与 mem_we 的取值。")
    table(doc,
          ["类型", "指令", "格式", "语义", "是否写寄存器", "是否写内存"],
          [["寄存器运算", "add", "R", "rd = rs1 + rs2", "是", "否"],
           ["寄存器运算", "sub", "R", "rd = rs1 − rs2", "是", "否"],
           ["寄存器运算", "and", "R", "rd = rs1 & rs2", "是", "否"],
           ["寄存器运算", "or", "R", "rd = rs1 | rs2", "是", "否"],
           ["立即数运算", "addi", "I", "rd = rs1 + imm", "是", "否"],
           ["访存", "lw", "I", "rd = Mem[rs1 + imm]", "是", "否"],
           ["访存", "sw", "S", "Mem[rs1 + imm] = rs2", "否", "是"],
           ["条件分支", "beq", "B", "if (rs1 == rs2) PC += imm", "否", "否"],
           ["条件分支", "bne", "B", "if (rs1 != rs2) PC += imm", "否", "否"],
           ["无条件跳转", "jal", "J", "rd = PC+4; PC += imm", "是", "否"]],
          widths=[3.0, 2.0, 1.4, 5.6, 2.6, 2.4])
    caption(doc, "表 3-1  十条指令一览")

    heading(doc, "3.2 控制信号真值表", 2)
    body(doc, "如果把 CPU 看作一台状态机，decoder 输出的 8 个控制信号就是它的「指令解释器」。"
              "下表是全设计中信息密度最高的一张表，也是答辩时最可能被追问的地方——"
              "任意指定一条指令、任意指定一个控制信号，都应当能从这张表直接读出取值和理由。")
    table(doc,
          ["指令", "reg_we", "mem_we", "wb_sel", "imm_sel", "alu_op", "alu_b_sel", "branch_op", "jump"],
          [["add", "1", "0", "00", "00", "000", "0", "00", "0"],
           ["sub", "1", "0", "00", "00", "001", "0", "00", "0"],
           ["and", "1", "0", "00", "00", "010", "0", "00", "0"],
           ["or", "1", "0", "00", "00", "011", "0", "00", "0"],
           ["addi", "1", "0", "00", "00", "000", "1", "00", "0"],
           ["lw", "1", "0", "01", "00", "000", "1", "00", "0"],
           ["sw", "0", "1", "00", "01", "000", "1", "00", "0"],
           ["beq", "0", "0", "—", "10", "000", "1", "01", "0"],
           ["bne", "0", "0", "—", "10", "000", "1", "10", "0"],
           ["jal", "1", "0", "10", "11", "000", "1", "00", "1"]],
          widths=[1.8, 1.6, 1.6, 1.6, 1.6, 1.8, 2.0, 2.0, 1.4], font_size=9)
    caption(doc, "表 3-2  控制信号真值表")

    body(doc, "编码含义：wb_sel 的 00/01/10 分别选择 ALU 结果、内存读出值、PC+4；"
              "imm_sel 的 00/01/10/11 分别对应 I/S/B/J 四种格式；"
              "alu_op 的 000/001/010/011 分别对应加、减、与、或；"
              "alu_b_sel 的 0 选 rs2、1 选立即数；branch_op 的 00/01/10 分别表示不分支、beq、bne。")

    body(doc, "表中有两处容易被误判为「不关心」，实际是硬要求：一是分支与跳转指令的 alu_op 必须为 000、"
              "alu_b_sel 必须为 1，因为这两类指令要用 ALU 计算 pc+imm 作为跳转目标，而不是做普通算术；"
              "二是 sw 的 wb_sel 取值无关紧要，因为其 reg_we 恒为 0，写回通路根本不会动作。"
              "把「无关紧要」和「必须为某值」分清，是读这张表最容易出错的地方。")

    heading(doc, "3.3 机器码与汇编对照", 2)
    body(doc, "为了验证译码与立即数拼接的正确性，全指令测试程序 w4_full 覆盖了十条指令、两条分支路径"
              "（跳与不跳）以及 jal 的两种用法，其汇编与机器码对照如下。该表同时是仿真判据的来源。")
    table(doc,
          ["地址", "机器码", "汇编", "期望结果"],
          [["0x00", "00300093", "addi x1, x0, 3", "x1 = 3"],
           ["0x04", "00F00113", "addi x2, x0, 15", "x2 = 15"],
           ["0x08", "0020F1B3", "and  x3, x1, x2", "x3 = 3"],
           ["0x0C", "0020E233", "or   x4, x1, x2", "x4 = 15"],
           ["0x10", "401102B3", "sub  x5, x2, x1", "x5 = 12"],
           ["0x14", "00208333", "add  x6, x1, x2", "x6 = 18"],
           ["0x18", "00302023", "sw   x3, 0(x0)", "Mem[0] = 3"],
           ["0x1C", "00402223", "sw   x4, 4(x0)", "Mem[1] = 15"],
           ["0x20", "00502423", "sw   x5, 8(x0)", "Mem[2] = 12"],
           ["0x24", "00602623", "sw   x6, 12(x0)", "Mem[3] = 18"],
           ["0x28", "00002383", "lw   x7, 0(x0)", "x7 = 3"],
           ["0x2C", "00C02403", "lw   x8, 12(x0)", "x8 = 18"],
           ["0x30", "00208663", "beq  x1, x2, 12", "3 ≠ 15，不跳"],
           ["0x34", "00100493", "addi x9, x0, 1", "x9 = 1"],
           ["0x38", "00209663", "bne  x1, x2, 12", "3 ≠ 15，跳到 0x44"],
           ["0x3C", "00200493", "addi x9, x0, 2", "被跳过"],
           ["0x44", "00A00513", "addi x10, x0, 10", "x10 = 10（bne 落点）"],
           ["0x48", "00118463", "beq  x3, x1, 8", "3 = 3，跳到 0x50"],
           ["0x50", "00C005EF", "jal  x11, 12", "跳到 0x5C；x11 = 0x54"],
           ["0x5C", "00D00693", "addi x13, x0, 13", "x13 = 13（jal 落点）"],
           ["0x60", "00D02A23", "sw   x13, 20(x0)", "Mem[5] = 13"],
           ["0x64", "0080006F", "jal  x0, 8", "跳到 0x6C"]],
          widths=[2.0, 3.2, 6.4, 5.4], font_size=9)
    caption(doc, "表 3-3  w4_full 程序汇编与机器码对照（节选）")

    # ---------------- 四、主要模块与控制逻辑 ----------------
    heading(doc, "四、主要模块与控制逻辑", 1)

    heading(doc, "4.1 decoder：把 opcode 翻译成控制信号", 2)
    body(doc, "decoder 是纯组合逻辑，没有任何时序元件。它的写法遵循「先给安全值、再按 opcode 覆盖」的范式："
              "在 case 之前把 8 个输出全部置为安全值（不写寄存器、不写内存、不跳转），"
              "再在具体分支里只改动需要改的信号。这样做有两个好处——非法指令自然落回安全值而不会乱写，"
              "同时避免了组合 always 块因分支不完整而推断出锁存器。")
    code_block(doc, """always @(*) begin
    // 默认：安全值（非法指令也落在这里）
    reg_we = 0; mem_we = 0; wb_sel = 2'b00; imm_sel = 2'b00;
    alu_op = 3'b000; alu_b_sel = 0; branch_op = 2'b00; jump = 0;

    case (opcode)
        7'b0010011: if (funct3 == 3'b000) begin        // addi
            reg_we = 1; alu_op = 3'b000; alu_b_sel = 1;
        end
        7'b0110011: begin                               // R 型
            reg_we = 1; alu_b_sel = 0;
            case (funct3)
                3'b000: alu_op = (funct7 == 7'b0100000) ? 3'b001 : 3'b000;  // sub / add
                3'b111: alu_op = 3'b010;                // and
                3'b110: alu_op = 3'b011;                // or
            endcase
        end
        // ... lw / sw / beq / bne / jal
    endcase
end""")
    body(doc, "这里有一个细节值得说明：add 与 sub 的 funct3 都是 000，硬件上只能靠 funct7 区分——"
              "funct7 为 0100000 时是 sub，为 0000000 时是 add。这是 RISC-V 编码中唯一需要看 funct7 的地方，"
              "也是初学者最容易漏掉的一处。")

    heading(doc, "4.2 imm_gen：四种格式的位切片", 2)
    body(doc, "立即数生成是十条指令里「看起来最简单、实际最容易错」的模块。I 型的 imm[11:0] 在指令中连续，"
              "直接截取即可；但 S、B、J 三种格式为了兼容性把立即数打散到了多个不连续字段，必须按位重新拼接。"
              "其中 B 型和 J 型的最低有效位恒为 0（指令按 2 字节对齐），编码时干脆不存储，解码时必须补回。")
    code_block(doc, """// B 型：{instr[31], instr[7], instr[30:25], instr[11:8], 1'b0}
2'b10: imm = {{19{instr[31]}}, instr[31], instr[7],
              instr[30:25], instr[11:8], 1'b0};
// J 型：{instr[31], instr[19:12], instr[20], instr[30:21], 1'b0}
2'b11: imm = {{11{instr[31]}}, instr[31], instr[19:12],
              instr[20], instr[30:21], 1'b0};""")
    body(doc, "三处设计要点：其一，末尾的 1'b0 不可省，漏掉会让跳转目标整体偏移 1 字节，PC 直接跑飞；"
              "其二，高位统一复制 instr[31] 做符号扩展，保证 addi x5, x0, -1 得到 0xFFFFFFFF 而非 0x00000FFF；"
              "其三，位切片表达式必须逐字对照规范，靠「看起来对称」去猜一定会错。"
              "本模块的正确性由 tb_imm_gen 的 15 条用例覆盖，含正数、负数与各格式的极值。")

    heading(doc, "4.3 regfile：为什么是两读一写", 2)
    body(doc, "端口数量不是随意设定的，而是从指令需求「数」出来的：端口数等于所有指令中同一拍最多同时访问的次数。"
              "add、sub、and、or、sw、beq、bne 都需要同时读出两个源操作数，因此读口必须是 2；"
              "而没有任何一条指令需要在同一拍写两个寄存器，因此写口 1 个即够。")
    body(doc, "为什么不能只留一个读口、一拍读两次？因为这是单周期架构：ALU 的 A、B 两个输入必须在同一时刻都有值，"
              "分两拍读就退化为多周期架构，整个设计的立论随之失效。"
              "反过来说，写口之所以不加到 2 个，除了没有指令需要，还因为写口远比读口昂贵——"
              "读口只是一个 32 选 1 的多路选择器，而写口需要 5→32 译码、32 根数据线扇出以及时钟沿同步，"
              "并且两个写口同时命中同一寄存器时还要额外仲裁。")
    body(doc, "x0 的保护做了两处，缺一不可：读侧在 rs1 或 rs2 为 0 时直接返回 0；写侧在 rd 为 0 时丢弃写操作。"
              "只保护读，x0 会被写脏；只保护写，读侧仍可能返回未知值。")
    code_block(doc, """assign rs1_data = (rs1 == 5'd0) ? 32'd0 : regs[rs1];
assign rs2_data = (rs2 == 5'd0) ? 32'd0 : regs[rs2];

always @(posedge clk) begin
    if (reg_we && (rd != 5'd0)) regs[rd] <= wdata;   // rd==0 丢弃
end""")
    body(doc, "另有一处副作用可以主动说明：addi 指令的 rs2 字段实际上是立即数的低位，会被当作寄存器号读出一个无关值；"
              "但由于 alu_b_sel 为 1，B 口选择的是立即数，该值进不了 ALU，属于「读了但被丢弃」，不产生任何影响。"
              "在波形上看到 addi 那一拍 rs2_data 有非零值是正常现象。")

    heading(doc, "4.4 alu 与 branch_unit", 2)
    body(doc, "ALU 实现加、减、与、或四种运算，规模虽小但复用度最高：加法这一路被五类指令共用——"
              "add 与 addi 的运算、lw 与 sw 的地址计算、beq/bne/jal 的跳转目标计算。"
              "正因为如此，ALU 的 A 口需要一个二选一：普通运算取 rs1，分支与跳转时取 pc。")
    body(doc, "branch_unit 独立成模块而非塞进 ALU，原因是它的输出是「条件成立与否」这一位布尔量，"
              "与 ALU 的 32 位数据结果语义不同，混在一起会降低可读性。其实现只有三行："
              "branch_op 为 01 时比较相等、为 10 时比较不等、为 00 时恒不成立。")

    heading(doc, "4.5 pc、imem 与 dmem", 2)
    body(doc, "pc 是全设计唯一必须复位的寄存器，采用异步低有效复位，保证复位信号一拉低就立即回到 0，不必等待时钟沿。"
              "imem 与 dmem 均为 64 字 × 32 位，对外收字节地址、内部取 addr[7:2] 作为字下标，"
              "这样既能与 PC 的「每次加 4」保持一致，也保留了后续扩展字节访存的空间。")
    body(doc, "两个存储器有一条共同的硬约束：读必须是组合的。"
              "如果给读操作加上时钟，指令要等一个沿才能取出，单周期的一条指令一拍完成就不成立了。"
              "写则相反，必须由时钟沿驱动，并且要判断写使能——否则每一条指令都会往内存里写入垃圾数据。"
              "imem 的上电初值全部填为 nop（0x00000013），使得取指越过程序末尾时不会跑出未知态，而是空转。")

    heading(doc, "4.6 cpu_top：三处二选一", 2)
    body(doc, "顶层不含运算逻辑，只做三处选择，而这三处恰好是整个设计中最需要解释清楚的地方。")
    code_block(doc, """// ① A 口：分支/跳转时接 pc，因为它要算的是 pc+imm 这个「地址」
assign alu_a = (jump || (branch_op != 2'b00)) ? pc_i : rs1_data;
// ② B 口：R 型取 rs2，其余取立即数
assign alu_b = alu_b_sel ? imm : rs2_data;
// ③ 写回三选一：ALU 结果 / 内存读出 / PC+4（jal 专用）
assign wdata = (wb_sel == 2'b01) ? mem_rdata_i :
               (wb_sel == 2'b10) ? pc_plus4   : alu_y_i;

assign mem_addr = alu_y_i;      // 访存地址就是 ALU 算出来的
assign pc_sel   = jump | branch_taken;                  // 不在 decoder 里算
assign pc_next  = pc_sel ? alu_y_i : pc_plus4;""")
    body(doc, "第一处是复用的体现：分支与跳转需要 pc+imm，而这个加法完全可以交给现成的 ALU 完成，"
              "代价仅仅是 A 口多一个 32 位二选一，省下的是一整个专用地址加法器。"
              "第二处区分了「操作数在寄存器里」与「操作数在指令里」两类情形。"
              "第三处是唯一无法回避的三选一：lw 要写回内存读出的值，jal 要写回 PC+4，两者都不在 ALU 输出上。")
    body(doc, "另外，pc_sel 刻意不放进 decoder，而是在顶层由 jump 与 branch_taken 相或得到。"
              "这样 decoder 只需声明「这条指令是否无条件跳」与「这条指令做哪种比较」，"
              "而不必知道比较结果——控制信号因此只依赖指令本身，不依赖运行期数据，边界更清晰。")

    # ---------------- 五、仿真验证 ----------------
    heading(doc, "五、仿真验证", 1)

    heading(doc, "5.1 验证方法：三层递进", 2)
    body(doc, "本设计采用三层验证结构，从下往上逐层收敛，任何一层失败都不会带入下一层。")
    table(doc,
          ["层次", "对象", "判据", "数量"],
          [["第一层", "单个模块", "给定输入激励，比对输出与手算真值", "8 个"],
           ["第二层", "整机 + 程序", "程序跑完，比对寄存器与内存的最终值", "5 个"],
           ["第三层", "波形", "逐拍比对 PC、指令、控制信号是否符合预期", "5 张图"]],
          widths=[2.4, 4.0, 8.4, 2.2])
    caption(doc, "表 5-1  三层验证结构")
    body(doc, "需要强调的是第三层的定位：波形不是「第一道判据」，而是「出问题之后的定位工具」。"
              "判断对错依赖第二层的自动比对（测试平台直接打印 PASS / FAIL），"
              "只有当某条判据失败时，才进入波形去找「从哪一拍开始不对、哪个信号先不对」。"
              "第 5.4 节给出的五张波形图，作用是「让人相信这些结论确实发生过」，而不是替代判据。")

    heading(doc, "5.2 单元级测试", 2)
    body(doc, "八个子模块各配一个测试平台，覆盖正常值与边界值。")
    table(doc,
          ["测试平台", "覆盖内容"],
          [["tb_pc", "复位归零；连续 +4 递增；异步复位在时钟沿之间的即时性"],
           ["tb_imem", "按字节地址取字；字内偏移不改变结果；越界区读出 nop"],
           ["tb_dmem", "写使能有效才写；未写单元保持原值；相邻字互不干扰"],
           ["tb_regfile", "x0 读恒为 0；x0 写被丢弃；两读口独立；写使能为 0 时不写"],
           ["tb_alu", "加 / 减 / 与 / 或四种运算；溢出回绕；非法 alu_op 输出 0"],
           ["tb_branch_unit", "beq 相等跳 / 不等不跳；bne 不等跳 / 相等不跳；非法编码不跳"],
           ["tb_imm_gen", "I/S/B/J 四型共 15 条用例，含负数与各型极值"],
           ["tb_decoder", "十条指令的控制信号逐条比对；非法 funct3/funct7 落回安全值"]],
          widths=[4.2, 12.6])
    caption(doc, "表 5-2  单元级测试覆盖")

    heading(doc, "5.3 程序级测试", 2)
    body(doc, "程序级测试把整机当作黑盒：灌入一段机器码，跑若干拍，然后直接读寄存器堆与数据存储器的内容比对期望值。"
              "四组程序按能力递进设计，最后一组覆盖全部十条指令。")
    table(doc,
          ["测试平台", "程序", "覆盖指令", "判据"],
          [["tb_cpu_top", "w2_add_sw", "addi / add / sw", "x1=5, x2=3, x3=8, Mem[0]=8"],
           ["tb_cpu_w3_sum", "w3_sum", "bne（循环回跳）", "x1=55, Mem[0]=55"],
           ["tb_cpu_w4_all", "w4_all", "and / or / sub / lw / sw", "x3=3, x4=15, x5=12, Mem[0..3]"],
           ["tb_cpu_w4_jal", "w4_jal", "jal（两条路径）", "x2=8, x4=4, Mem[4]=4"],
           ["tb_cpu_w4_full", "w4_full", "全部十条", "14 个寄存器 + 7 个内存字全部命中"]],
          widths=[3.6, 2.6, 4.6, 6.0], font_size=9)
    caption(doc, "表 5-3  程序级测试")

    body(doc, "其中 w3_sum 与 w4_full 两组最能说明问题。w3_sum 用一个三重循环累加 1 到 10，"
              "把 bne 的回跳能力转化为一个可校验的数值 55；若分支目标算错一个字节，累加结果会立刻偏离。"
              "w4_full 则把「跳」与「不跳」两条路径都写进同一个程序：beq 在 0x30 处条件不成立而顺序执行，"
              "在 0x48 处条件成立而跳到 0x50；bne 在 0x38 处条件成立而跳过两条指令。"
              "这种设计使得任何一条分支路径接反，都会导致后续所有寄存器值连锁错误。")

    heading(doc, "5.4 波形证据", 2)
    body(doc, "以下五张波形均由测试平台导出的 VCD 文件自动渲染，渲染脚本随仓库提供，任何人重新仿真都能得到一致结果。"
              "读图方法统一为：以 pc 为索引「竖着切一刀」，同一竖直位置上的所有信号属于同一条指令。")

    body(doc, "第一张是第 2 周验收的基线程序，四条指令构成一个最小闭环。"
              "可以看到 pc 每拍加 4，指令依次为 addi、addi、add、sw；"
              "mem_we 在整个窗口中只出现一个 10 ns 的孤立高电平，正好落在 sw 那一拍——这一处就足以证明"
              "译码器没有把写使能错误地常置为 1。")
    figure(doc, "waveforms/fig01_w2.png",
           "图 5-1  W2 基线：addi / addi / add / sw 的逐拍波形")

    body(doc, "第二张是分支能力的直接证据。pc 在 0x0C、0x10、0x14 三个地址之间反复绕圈，"
              "每次到达 0x14（bne 所在位置）后不是加 4 前进，而是跳回 0x0C。"
              "配合 alu_y 上出现的累加值序列，可以肉眼看出累加器在逐步增长。")
    figure(doc, "waveforms/fig02_w3.png",
           "图 5-2  W3 循环：bne 回跳使 pc 在 0x0C–0x14 之间循环")

    body(doc, "第三张专门观察控制信号。它把「指令变、控制信号跟着变」这件事直接画了出来："
              "reg_we 在 or / sub / add 三拍为高，进入连续四条 sw 时拉低，到 lw 那一拍重新拉高；"
              "wb_sel 在全部算术指令与 sw 期间恒为 0，只在 lw 那一拍变为 1；"
              "imm_sel 在 R 型指令期间为 0、进入 sw 时变为 1；"
              "alu_op 则依次为 3（or）、1（sub）、0（add），随后在访存指令上保持 0。"
              "这几条变化把表 3-2 的真值表在时间轴上复现了一遍。")
    figure(doc, "waveforms/fig03_ctrl.png",
           "图 5-3  W4 控制信号：decoder 输出随指令逐拍切换")

    body(doc, "第四张放大 jal 那一拍，用来说明为什么 wb_sel 必须有 2 位。"
              "pc 为 0x50、指令为 00C005EF（jal x11, 12）时，alu_y 显示 0x5C——这是跳转目标；"
              "而写回值显示 0x54——这是 PC+4，即返回地址。两个数值同时存在、互不相同，"
              "最终由 wb_sel=2 选中后者写入 x11。若 wb_sel 只有 1 位，这个 0x54 就无处可取。")
    figure(doc, "waveforms/fig04_jal.png",
           "图 5-4  jal 的双路径：跳转目标与返回地址同时存在")

    body(doc, "第五张观察访存通路。四条 sw 期间 mem_we 保持高电平，mem_addr 依次为 0、4、8、0x0C，"
              "对应四条指令的 rs1+imm；mem_wdata 依次为 3、15、12、18，正是被存寄存器 x3、x4、x5、x6 的值。"
              "紧接着的 lw 期间 mem_we 拉低，mem_rdata 依次读出 3 与 18，与之前写入的内容对应。"
              "注意在非访存指令期间 mem_addr 仍显示数值，这是因为它直接接在 ALU 输出上，属于「悬空但无害」的信号，"
              "只有 mem_we 为高的那一拍才具有实际意义。")
    figure(doc, "waveforms/fig05_mem.png",
           "图 5-5  访存通路：写使能、地址与写数据的对应关系")

    heading(doc, "5.5 回归结果", 2)
    body(doc, "全部 13 个测试平台在 Icarus Verilog 14.0 与 Vivado 2026.1 xsim 两条工具链下均通过，结果一致，"
              "说明设计不依赖某一款仿真器的语义细节。")
    table(doc,
          ["测试平台", "结果", "测试平台", "结果"],
          [["tb_pc", "PASS", "tb_decoder", "PASS"],
           ["tb_imem", "PASS", "tb_cpu_top", "PASS"],
           ["tb_dmem", "PASS", "tb_cpu_w3_sum", "PASS"],
           ["tb_regfile", "PASS", "tb_cpu_w4_all", "PASS"],
           ["tb_alu", "PASS", "tb_cpu_w4_jal", "PASS"],
           ["tb_branch_unit", "PASS", "tb_cpu_w4_full", "PASS"],
           ["tb_imm_gen", "PASS", "合计", "13 / 13"]],
          widths=[4.2, 3.0, 4.2, 3.0])
    caption(doc, "表 5-4  回归结果（两条工具链一致）")

    # ---------------- 六、问题与解决 ----------------
    heading(doc, "六、遇到的问题与解决", 1)
    body(doc, "本节记录设计与验证过程中实际踩到的六个坑。它们大多不是「写错代码」，"
              "而是「对工具或对单周期语义的理解偏差」，因此比代码本身更值得记录。")
    table(doc,
          ["现象", "根因", "解决"],
          [["仿真中 instr 全为 0，但 pc 在正常递增",
            "$readmemh 的相对路径以 xsim 工作目录（sim/sim_1/behav/xsim）为基准，读不到文件时静默填 0 且不报错",
            "改为在测试平台里用层次引用直接写入 u_imem.mem，并在文档中固化工作目录约定"],
           ["整机仿真只能跑出第一条指令的结果",
            "曾给 imem 的读操作加了时钟，导致取指要等一个沿",
            "改为纯组合读 assign instr = mem[addr[7:2]]，回归" ],
           ["x0 的值被意外改写",
            "只在写侧做了 rd==0 保护，读侧仍返回存储器内容",
            "读侧与写侧同时保护：读 rs==0 直接返回 0，写 rd==0 丢弃"],
           ["jal 无法实现",
            "写回选择信号最初设计为 1 位，只能区分 ALU 结果与内存数据",
            "扩展为 2 位，增加「PC+4」这一路，并在顶层的写回三选一中实现"],
           ["仓库与工程目录出现两份同名 .v，改动不生效",
            "Vivado 图形界面添加源文件时勾选了 Copy sources into project",
            "改为用 Tcl 的 add_files（引用而非复制）；图形界面添加时取消勾选该项"],
           ["工程文件在其他同学机器上打不开",
            ".xpr 与 Vivado 版本强绑定，且所选器件 xc7vx485t 不在免费授权的器件范围内",
            "约定 .xpr 不入库，只提交 RTL 与脚本；文档中注明器件不要改，并说明授权差异"]],
          widths=[5.2, 6.6, 5.0], font_size=9)
    caption(doc, "表 6-1  问题与解决")
    body(doc, "第三条与第四条值得再补充一句：它们都不是编码错误，而是「接口定义没想清楚」。"
              "x0 的保护如果只做一半，单测能过、整机才会暴露；wb_sel 的位宽如果只看单条指令，"
              "前九条都能实现，只有 jal 会失败。这类问题提示我们，接口契约应当在写代码之前就冻结，"
              "而不是边写边改。")

    # ---------------- 七、成员分工 ----------------
    heading(doc, "七、成员分工", 1)
    body(doc, "本组共 14 人，按「硬件 9 + 软件 4 + 文档 1」划分。硬件是一人一个 .v：8 个功能模块加 1 个顶层集成。"
              "顶层集成属于硬件 —— 它写的是 cpu_top.v，做的是例化与连线，拥有对外端口契约，只是不实现功能逻辑。"
              "软件按数据通路切成 4 块，不按指令切：add 与 sub 只差 funct7，分开验是重复劳动；lw 与 sw 必须成对才成立。"
              "运算、访存、控制流三条通路加一次全指令回归，把 10 条指令盖满，不重不漏。")
    table(doc,
          ["编号", "姓名", "角色", "本周任务", "下周方向"],
          [["01", "【姓名】", "pc.v 程序计数器", "照端口重写；激励含复位中途拉低", "加 stall / halt，配顶层停机"],
           ["02", "【姓名】", "imem.v 指令存储器", "照端口重写；激励含越界取指读 nop", "自加载 hex，去掉 tb 层次引用"],
           ["03", "【姓名】", "decoder.v 主译码器", "照端口重写；10 条指令逐条比对控制信号", "扩展 lui / auipc"],
           ["04", "【姓名】", "imm_gen.v 立即数生成", "照端口重写；I/S/B/J 各型含负数与极值", "支持 U 型，覆盖全 32 位"],
           ["05", "【姓名】", "regfile.v 寄存器堆", "照端口重写；x0 读写双保护", "写后直通，减轻读依赖"],
           ["06", "【姓名】", "alu.v 算术逻辑单元", "照端口重写；溢出回绕与非法 op", "扩展 slt / sll / srl"],
           ["07", "【姓名】", "branch_unit.v 分支比较", "照端口重写；四态 × 相等/不等", "扩展 blt / bge"],
           ["08", "【姓名】", "dmem.v 数据存储器", "照端口重写；写使能与同址覆盖", "加字节写使能 sb / sh"],
           ["09", "【姓名】", "cpu_top.v 顶层集成", "全组端口核对表，签字冻结契约", "加 halt，治程序跑完空转"],
           ["10", "【姓名】", "软件 · 运算通路", "addi/add/sub/and/or 跑通并判读波形", "边界程序：溢出、全 1、负数"],
           ["11", "【姓名】", "软件 · 访存通路", "lw/sw 地址计算与写后回读", "非对齐、地址回卷、同址覆盖"],
           ["12", "【姓名】", "软件 · 控制流", "beq/bne/jal 命中与不命中两条路径", "嵌套分支、双向跳转"],
           ["13", "【姓名】", "软件 · 全指令回归", "10 条组合程序，双工具链结果一致", "自动回归脚本，一键出结论"],
           ["14", "【姓名】", "文档与交付", "补名单组号、重打交付包", "报告补实测数据与优化结论"]],
          widths=[1.1, 2.1, 4.5, 5.0, 4.1], font_size=8)
    caption(doc, "表 7-1  成员分工与两周任务")
    body(doc, "硬件与软件两层验证不能互相替代：硬件组自己写激励，验的是「模块边界对不对」；"
              "软件组跑整机程序，验的是「这个模块有没有被正确接进整条数据通路」。"
              "同一条通路两层各看一半，缺哪一半都会留盲区。"
              "本周的任务是每人认领并自证 —— 硬件组不看现成代码，只按 interface.md 的端口从零写一遍，"
              "再写激励证明自己那一版能用；下周在此基础上做优化，方向见表 7-1 最后一列。")

    # ---------------- 八、复现步骤 ----------------
    heading(doc, "八、复现步骤", 1)
    body(doc, "仓库中的全部结果均可复现。以下命令在仓库根目录执行。")
    code_block(doc, """# 1) 用 Icarus Verilog 跑全部 13 个测试平台
for %f in (tb\\tb_*.v) do @(
    iverilog -g2012 -o build\\out.vvp rtl\\*.v %f && vvp build\\out.vvp
)

# 2) 用 Vivado 批量模式跑（不依赖 .xpr）
vivado -mode batch -source sim\\run_sim.tcl

# 3) 由 VCD 重新渲染波形图
python tools\\vcd_wave.py --vcd tb_cpu_w4_full.vcd ^
    --scope tb_cpu_w4_full.u_cpu_top ^
    --signals clk,pc,instr,reg_we,wb_sel --t0 125 --t1 205 ^
    --cycle 10 --title "控制信号" --out waveforms\\fig03_ctrl.png""")
    body(doc, "第 3 步是本次新增的能力：波形不再依赖屏幕截图，而是由 VCD 渲染成图，"
              "换一台机器、换一个时间重跑，得到的图完全一致。这使得报告中每一张波形都可以被独立复核。")

    # ---------------- 附录 ----------------
    heading(doc, "附录 A  文件清单", 1)
    table(doc,
          ["目录", "内容"],
          [["rtl/", "9 个 RTL 源文件（pc / imem / decoder / imm_gen / regfile / alu / branch_unit / dmem / cpu_top）"],
           ["tb/", "13 个测试平台（8 个单元级 + 5 个程序级）"],
           ["prog/", "5 组测试程序（.s 汇编清单 + .hex 机器码）"],
           ["docs/", "接口契约、验证报告、调研笔记、问题记录"],
           ["sim/", "Vivado 批量仿真脚本（Tcl）"],
           ["tools/", "VCD 波形渲染脚本"],
           ["waveforms/", "5 张波形图（PNG）与原始 VCD"]],
          widths=[3.4, 13.4], font_size=9.5)

    os.makedirs(os.path.dirname(OUT_DOCX), exist_ok=True)
    doc.save(OUT_DOCX)
    print("saved:", OUT_DOCX)


if __name__ == "__main__":
    build()
