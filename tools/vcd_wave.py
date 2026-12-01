#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
vcd_wave.py —— 把 Icarus / Vivado 产生的 VCD 渲染成时序波形图（PNG）

为什么要有这个脚本
------------------
课程报告与答辩需要"能自证"的波形图。屏幕截图不可复现、换台机器就没了；
本脚本把"VCD → PNG"固定成一条命令：任何人 clone 仓库、重跑仿真，
都能得到完全一致的图。

用法
----
    python tools/vcd_wave.py --vcd tb_cpu_w4_full.vcd \
        --scope tb_cpu_w4_full.u_cpu_top \
        --signals clk,rst_n,pc,instr,reg_we,wb_sel,imm_sel,alu_op \
        --t0 100 --t1 220 --title "W4 控制信号" --out waveforms/x.png

    # 改名显示：pc=PC、instr=指令
    --signals pc=PC,instr=指令

约定
----
* 自动读 $timescale，最终统一换算成 ns。
* 位宽 1 画方波；位宽 >1 画总线（横线 + 跳变竖线 + 十六进制标注）。
* x / z 原样标注——未知态必须看得见，不许吞。
* 标签按格子宽度自动缩字号，放不下就不画（避免糊成一团）。
"""

import argparse
import os
import re
import sys
from collections import defaultdict

import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.ticker import MultipleLocator

matplotlib.rcParams["font.sans-serif"] = [
    "Microsoft YaHei", "SimHei", "Noto Sans CJK SC", "DejaVu Sans"]
matplotlib.rcParams["axes.unicode_minus"] = False

TS_UNIT = {"s": 1e9, "ms": 1e6, "us": 1e3, "ns": 1.0, "ps": 1e-3, "fs": 1e-6}


# --------------------------------------------------------------------------
# VCD 解析
# --------------------------------------------------------------------------
class VCD:
    def __init__(self):
        self.scope_vars = {}                 # "a.b" -> {name: (code, width)}
        self.changes = defaultdict(list)     # code -> [(t_ns, value_str)]
        self.timescale_ns = 1.0

    # ---- 公共入口 --------------------------------------------------------
    def parse(self, path):
        with open(path, "r", encoding="utf-8", errors="replace") as fh:
            raw = fh.read()

        m = re.search(r"\$timescale\s+(\d+)\s*([munpf]?s)", raw)
        if m:
            self.timescale_ns = int(m.group(1)) * TS_UNIT[m.group(2)]

        cur_scope = []
        t = 0.0
        for raw_line in raw.splitlines():
            line = raw_line.strip()
            if not line:
                continue

            if line.startswith("#"):
                try:
                    t = int(line[1:]) * self.timescale_ns
                except ValueError:
                    pass
                continue

            if line.startswith("$"):
                if line.startswith("$scope"):
                    parts = line.split()
                    if len(parts) >= 3:
                        cur_scope.append(parts[2])
                elif line.startswith("$upscope"):
                    if cur_scope:
                        cur_scope.pop()
                elif line.startswith("$var"):
                    parts = line.split()
                    if len(parts) >= 5:
                        width, code, name = int(parts[2]), parts[3], parts[4]
                        scope = ".".join(cur_scope)
                        self.scope_vars.setdefault(scope, {})[name] = (code, width)
                # $timescale / $enddefinitions / $dumpvars / $dumpall / $end
                # 全部不需要额外处理：$dumpvars 里的值下面按 t=0 正常应用
                continue

            # 值变化行（$dumpvars 块里的初值也走这里，t 默认为 0）
            self._apply(line, t)

        return self

    # ---- 单行值变化 ------------------------------------------------------
    def _apply(self, line, t):
        if line[0] in "bB":
            body = line[1:].strip()
            if " " in body:
                val, code = body.split(None, 1)
            else:
                m = re.match(r"([01xzXZ]+)(\S+)$", body)
                if not m:
                    return
                val, code = m.group(1), m.group(2)
            self.changes[code.strip()].append((t, val.strip().lower()))
        elif line[0] in "01xzXZ":
            self.changes[line[1:].strip()].append((t, line[0].lower()))
        # r / real 值本设计用不到，忽略

    # ---- 取某信号的跳变序列 ----------------------------------------------
    def transitions(self, scope, name):
        sv = self.scope_vars.get(scope, {})
        if name not in sv:
            return None, 0
        code, width = sv[name]
        seq = sorted(self.changes.get(code, []), key=lambda x: x[0])

        out, last = [], None
        for tt, vv in seq:
            # 补齐位宽：VCD 里 1 位向量可能写成 "1"
            if len(vv) < width:
                vv = vv.rjust(width, "0" if not any(c in "xz" for c in vv) else vv[0])
            if last != vv:
                out.append((tt, vv))
                last = vv
        if not out:
            return [(0.0, "0" * width)], width
        return out, width


# --------------------------------------------------------------------------
# 渲染
# --------------------------------------------------------------------------
def fmt_val(v, width):
    if any(c in "xz" for c in v):
        return v
    try:
        n = int(v, 2)
    except ValueError:
        return v
    if width == 1:
        return str(n)
    return format(n, "0{}X".format((width + 3) // 4))


def _split_by_cycle(ts, te, cycle):
    """把 [ts, te) 按 cycle 边界切开，用于"每个时钟周期都标一次值"。"""
    if not cycle or cycle <= 0:
        return [(ts, te)]
    out, cur = [], ts
    while cur < te - 1e-9:
        nxt = min(te, (int(cur / cycle) + 1) * cycle)
        if nxt - cur < 1e-9:
            break
        out.append((cur, nxt))
        cur = nxt
    return out or [(ts, te)]


def render(vcd, rows, t0, t1, title, out, dpi=170, cycle=0):
    span = max(t1 - t0, 1.0)
    fig_w = min(26.0, max(11.0, span / 10.0 * 0.52 + 5.0))
    fig_h = 0.66 * len(rows) + 1.6

    fig, ax = plt.subplots(figsize=(fig_w, fig_h), dpi=dpi)
    fig.patch.set_facecolor("white")
    ax.set_facecolor("white")

    # 估算绘图区宽度（pt），用于自动字号
    plot_w_pt = fig_w * 72 * 0.86

    y = len(rows)
    for name, label in rows:
        seq, width = vcd.transitions(vcd.scope, name)
        if seq is None:
            seq, width = [(0.0, "0")], 1

        pre = [p for p in seq if p[0] <= t0]
        win = [(t0, pre[-1][1] if pre else seq[0][1])]
        win += [(tt, vv) for tt, vv in seq if t0 < tt <= t1]
        win.append((t1 + 1e-9, win[-1][1]))

        is_bit = (width == 1)
        hi, lo = y + 0.32, y - 0.06
        color = "#123f7c" if is_bit else "#0f6b52"

        if is_bit:
            xs, ys = [], []
            for k, (tt, vv) in enumerate(win):
                lvl = hi if vv == "1" else lo
                if k == 0:
                    xs += [tt, tt]; ys += [lvl, lvl]
                else:
                    xs += [tt, tt]; ys += [ys[-1], lvl]
            ax.plot(xs, ys, color=color, lw=1.5, solid_joinstyle="miter",
                    solid_capstyle="butt")
        else:
            ax.plot([t0, t1], [y, y], color=color, lw=1.1, zorder=1)
            for k in range(1, len(win) - 1):
                ax.plot([win[k][0]] * 2, [y - 0.17, y + 0.17],
                        color=color, lw=1.1, zorder=2)
            for k in range(len(win) - 1):
                ts, te = win[k][0], win[k + 1][0]
                txt = fmt_val(win[k][1], width)
                for s0, s1 in _split_by_cycle(ts, te, cycle):
                    seg_pt = (s1 - s0) / span * plot_w_pt
                    fs = seg_pt / (max(len(txt), 1) * 0.60)
                    if fs < 4.6:
                        continue
                    fs = min(7.8, fs)
                    ax.text((s0 + s1) / 2.0, y + 0.24, txt,
                            ha="center", va="bottom", fontsize=fs,
                            family="monospace", color=color, zorder=3)

        # 中文标签不能用 monospace（缺 CJK 字形），按是否含非 ASCII 切换字体
        fam = "monospace"
        if any(ord(c) > 127 for c in label):
            fam = matplotlib.rcParams["font.sans-serif"][0]
        ax.text(t0 - span * 0.010, y, label,
                ha="right", va="center", fontsize=9.2, family=fam)
        y -= 1

    ax.set_xlim(t0, t1)
    ax.set_ylim(0.55, len(rows) + 0.85)
    ax.set_yticks([])
    ax.set_xlabel("时间 (ns)", fontsize=8.5)
    step = max(10, int(round(span / 12 / 10)) * 10)
    ax.xaxis.set_major_locator(MultipleLocator(step))
    ax.tick_params(axis="x", labelsize=8)
    ax.grid(axis="x", color="#e2e2e2", lw=0.7)
    for side in ("top", "right", "left"):
        ax.spines[side].set_visible(False)
    ax.set_title(title, loc="left", fontsize=12.5, pad=12)

    fig.tight_layout()
    os.makedirs(os.path.dirname(os.path.abspath(out)) or ".", exist_ok=True)
    fig.savefig(out, dpi=dpi, facecolor="white", bbox_inches="tight")
    plt.close(fig)
    print("saved:", out)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--vcd", required=True)
    ap.add_argument("--scope", required=True)
    ap.add_argument("--signals", required=True, help="name 或 name=显示名，逗号分隔")
    ap.add_argument("--t0", type=float, default=0.0)
    ap.add_argument("--t1", type=float, default=None)
    ap.add_argument("--title", default="")
    ap.add_argument("--out", required=True)
    ap.add_argument("--cycle", type=float, default=0.0,
                    help="按时钟周期重复标注总线值（ns），如 10；0 表示每段只标一次")
    a = ap.parse_args()

    v = VCD().parse(a.vcd)
    v.scope = a.scope
    if a.scope not in v.scope_vars:
        print("可用 scope：", list(v.scope_vars.keys()), file=sys.stderr)
        sys.exit(1)

    rows = []
    for item in a.signals.split(","):
        item = item.strip()
        if not item:
            continue
        nm, lb = (item.split("=", 1) + [item])[:2] if "=" in item else (item, item)
        rows.append((nm.strip(), lb.strip()))

    t1 = a.t1
    if t1 is None:
        all_t = [tt for seq in v.changes.values() for tt, _ in seq]
        t1 = max(all_t) if all_t else 100.0

    render(v, rows, a.t0, t1, a.title, a.out, cycle=a.cycle)


if __name__ == "__main__":
    main()
