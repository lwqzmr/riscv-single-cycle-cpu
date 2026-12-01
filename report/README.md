# report/ — 报告与 PPT

期末才往里放，平时不用。

## 当前文件

| 文件 | 说明 |
| --- | --- |
| `期末报告_v1.docx` | 报告源文件（可用 `build_report.py` 重新生成） |
| `期末报告_v1.pdf` | 交作业用 PDF，由 docx 经 Word 导出，与 docx 同版本 |
| `答辩PPT_v1.pptx` | 课堂汇报，18 页，16:9 |
| `build_report.py` | 报告生成脚本（python-docx） |
| `build_ppt.py` | PPT 生成脚本（python-pptx） |

两个脚本都是纯文本，改文字、改数据直接改脚本再跑一遍即可，避免手工在 Word/PPT 里
改到版本失控。

## 放什么

| 文件 | 说明 |
| --- | --- |
| `期末报告_v3.pdf` | 带版本号，不要用"最终版""最终版2""真最终版" |
| `答辩PPT_v2.pptx` | — |
| `顶层框图.png` | 报告里用的图，原图放这里 |

## 规矩

1. **必须列出全部成员及实际分工**（任务书写 15 人，实际 14 人，这一条最容易丢分）。
   —— v1 第七章已按 14 人排好表，姓名仍是 `【姓名】` 占位，交前必须逐个填上。
2. 用了 AI 辅助的模块要如实写明（任务书没有规定评分口径，是否加分以助教确认为准）。
3. 报告成品是二进制文件，改一次就多一份历史，仓库会变大。**定稿前别频繁提交**，用群文件传草稿。
4. 文件名不要带空格。

## 重新生成

```powershell
python report\build_report.py     # → 期末报告_v1.docx
python report\build_ppt.py        # → 答辩PPT_v1.pptx
```

PDF 由 docx 经 Word COM 导出（本机 Word 16.0 可用）：

```powershell
$word = New-Object -ComObject Word.Application
$d = $word.Documents.Open("...\report\期末报告_v1.docx", $false, $true)
$d.SaveAs([ref]"...\report\期末报告_v1.pdf", [ref]17)
$d.Close($false); $word.Quit()
```

波形图不在本目录，在 `waveforms/`，由 `tools/vcd_wave.py` 从 VCD 渲染。
