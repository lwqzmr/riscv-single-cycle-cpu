# 生成 report\vivado\ 源码快照，并把整个 report 打成 zip
# 用法（在 report 目录里）： powershell -ExecutionPolicy Bypass -File .\打包.ps1
# 什么时候跑：改完仓库根目录的 rtl\ / tb\ / prog\ 之后，重新出包前跑一次。

$ErrorActionPreference = 'Stop'

$report = $PSScriptRoot
$repo   = Split-Path -Parent $report            # report 的上一级 = 仓库根
$pkg    = Join-Path $report 'vivado'
$zip    = Join-Path (Split-Path -Parent $repo) '数字电路期末大实验_14组.zip'
$topName = '数字电路期末大实验_14组'

# ---- 1. 刷新源码快照（只覆盖内容目录，riscv_cpu.xpr 不动） ----
New-Item -ItemType Directory -Path $pkg -Force | Out-Null
foreach ($d in 'rtl', 'tb', 'prog', 'sim', 'tools', 'waveforms') {
    $srcDir = Join-Path $repo $d
    $dstDir = Join-Path $pkg  $d
    if (-not (Test-Path $srcDir)) { Write-Host "跳过（不存在）: $d"; continue }
    if (Test-Path $dstDir) { Remove-Item $dstDir -Recurse -Force }
    Copy-Item -Path $srcDir -Destination $dstDir -Recurse -Force
}
Get-ChildItem (Join-Path $pkg 'waveforms') -Filter '*.vcd' -File -ErrorAction SilentlyContinue | Remove-Item -Force
# 清掉 Vivado 打开工程时生成的缓存目录，别打进包里
foreach ($junk in 'riscv_cpu.cache', 'riscv_cpu.hw', 'riscv_cpu.ip_user_files') {
    $jp = Join-Path $pkg $junk
    if (Test-Path $jp) { Remove-Item $jp -Recurse -Force }
}
Get-ChildItem $pkg -Filter '__pycache__' -Recurse -Directory -ErrorAction SilentlyContinue | Remove-Item -Recurse -Force

$nRtl = (Get-ChildItem (Join-Path $pkg 'rtl') -Filter *.v).Count
$nTb  = (Get-ChildItem (Join-Path $pkg 'tb')  -Filter *.v).Count
if ($nRtl -ne 9 -or $nTb -ne 13) { Write-Warning "rtl=$nRtl tb=$nTb，和预期的 9/13 不一致，检查一下" }
if (-not (Test-Path (Join-Path $pkg 'riscv_cpu.xpr'))) { throw "缺少 riscv_cpu.xpr，工程打不开" }

# ---- 2. 暂存成「一个顶层文件夹」，再压缩 ----
$stage = Join-Path $env:TEMP $topName
if (Test-Path $stage) { Remove-Item $stage -Recurse -Force }
New-Item -ItemType Directory -Path $stage | Out-Null
Get-ChildItem $report -Force | Where-Object { $_.Name -notin '打包.ps1', '__pycache__' } |
    Copy-Item -Destination $stage -Recurse -Force

if (Test-Path $zip) { Remove-Item $zip -Force }
Compress-Archive -Path $stage -DestinationPath $zip -CompressionLevel Optimal
Remove-Item $stage -Recurse -Force

$size = [math]::Round((Get-Item $zip).Length / 1MB, 2)
Write-Host "完成: $zip  ($size MB)"
Write-Host "      内含 rtl $nRtl 个 / tb $nTb 个，工程: vivado\riscv_cpu.xpr"
