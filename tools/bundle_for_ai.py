#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
bundle_for_ai.py —— 把仓库代码拼成一个纯文本文件，供外部 AI 一次性读完。

用法（仓库根目录）：
    python tools/bundle_for_ai.py

输出：AI_FULL_CODE.md
它会被推到仓库里，外部的 AI 读 raw 链接即可拿到全部代码。

排除规则见 INCLUDE / SKIP。
"""
import os

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "AI_FULL_CODE.md")

# 要打包的目录（按顺序）
INCLUDE_DIRS = ["rtl", "tb", "prog"]
# 单独要打包的文件
INCLUDE_FILES = ["docs/interface.md", "for-ai.md"]

# 单个文件超过这个字节数就跳过（防止误打包大文件）
MAX_BYTES = 200 * 1024

SKIP_EXT = {".png", ".jpg", ".jpeg", ".gif", ".svg", ".pdf", ".docx", ".pptx",
            ".wdb", ".vcd", ".zip", ".bit", ".dcp", ".jou", ".log", ".vvp"}
SKIP_NAMES = {"README.md"}  # 各目录的 README 是说明，正文里已概括

LANG = {".v": "verilog", ".s": "asm", ".hex": "text", ".md": "markdown", ".py": "python"}


def collect():
    items = []
    for d in INCLUDE_DIRS:
        base = os.path.join(ROOT, d)
        if not os.path.isdir(base):
            continue
        for name in sorted(os.listdir(base)):
            p = os.path.join(base, name)
            if not os.path.isfile(p):
                continue
            if os.path.splitext(name)[1].lower() in SKIP_EXT:
                continue
            if name in SKIP_NAMES:
                continue
            items.append(os.path.relpath(p, ROOT).replace("\\", "/"))
    for f in INCLUDE_FILES:
        p = os.path.join(ROOT, f)
        if os.path.isfile(p):
            items.append(f)
    return items


def main():
    files = collect()
    total = 0
    body = []

    body.append("# 全仓库代码（供 AI 阅读）\n")
    body.append("> 本文件由 `tools/bundle_for_ai.py` 自动生成，**不要手改**。\n")
    body.append("> 代码更新后重跑脚本即可。项目说明见仓库根目录的 `for-ai.md`。\n")
    body.append("\n## 文件清单\n")
    for f in files:
        body.append("- `%s`\n" % f)
    body.append("\n---\n")

    for f in files:
        p = os.path.join(ROOT, f)
        size = os.path.getsize(p)
        if size > MAX_BYTES:
            body.append("\n## `%s`\n\n（文件 %d KB，超过上限，已跳过）\n" % (f, size // 1024))
            continue
        try:
            txt = open(p, encoding="utf-8").read()
        except UnicodeDecodeError:
            body.append("\n## `%s`\n\n（非 UTF-8 文本，已跳过）\n" % f)
            continue
        total += len(txt)
        ext = os.path.splitext(f)[1].lower()
        lang = LANG.get(ext, "")
        # 用四个反引号，避免和 md 文件内部的 ``` 冲突
        body.append("\n## `%s`\n\n````%s\n%s\n````\n" % (f, lang, txt.rstrip()))

    head = "".join(body[:5])
    rest = "".join(body[5:])
    with open(OUT, "w", encoding="utf-8", newline="\n") as fp:
        fp.write(head + rest)

    size = os.path.getsize(OUT)
    print("已生成 %s" % OUT)
    print("文件数: %d" % len(files))
    print("总大小: %.1f KB（约 %d 千 token）" % (size / 1024, size / 1024 / 4))


if __name__ == "__main__":
    main()
