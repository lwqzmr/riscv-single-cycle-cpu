#==========================================================
# 文件名  : run_regress.ps1
# 功能    : 13 号一键回归脚本（Icarus Verilog）
# 用法    : 在仓库根目录执行
#           pwsh members/13-邓阳博/run_regress.ps1
# 说明    : 1) 编译 rtl/*.v 与 tb/*.v 下全部公共测试台逐个运行；
#           2) 编译并运行本目录认领指令自检台 tb_r2_13_sra_regress.v；
#           3) 每个测试台以输出 “PASS: 0 error” 判通过，末尾汇总
#              通过/失败数量；任一失败则退出码非 0。
# 环境变量: IV_BIN 可指向 iverilog/vvp 所在目录（默认在 PATH 中查找）
#==========================================================
$ErrorActionPreference = "Stop"

# 仓库根目录 = 本脚本所在目录的上两级
$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$repoRoot  = Resolve-Path (Join-Path $scriptDir "..\..")
Set-Location $repoRoot

# 定位 iverilog / vvp
$ivBin = if ($env:IV_BIN) { $env:IV_BIN } else { "" }
function Find-Exe($name) {
    if ($ivBin -and (Test-Path (Join-Path $ivBin "$name.exe"))) {
        return (Join-Path $ivBin "$name.exe")
    }
    $cmd = Get-Command $name -ErrorAction SilentlyContinue
    if ($cmd) { return $cmd.Source }
    return $name
}
$iverilog = Find-Exe "iverilog"
$vvp      = Find-Exe "vvp"

$rtlFiles = Get-ChildItem "rtl\*.v" | ForEach-Object { $_.FullName }
$workDir  = Join-Path $repoRoot ".regress_tmp"
New-Item -ItemType Directory -Force -Path $workDir | Out-Null

$pass = 0
$fail = 0
$failedNames = @()

function Run-One($tbPath, $label) {
    $vvpFile = Join-Path $workDir ("regress_{0}.vvp" -f ($label -replace '[^A-Za-z0-9]', '_'))
    $compileArgs = @("-g2001", "-o", $vvpFile) + $rtlFiles + @($tbPath)
    & $iverilog @compileArgs 2>&1 | Out-Null
    if ($LASTEXITCODE -ne 0) {
        Write-Host "[COMPILE FAIL] $label" -ForegroundColor Red
        $script:fail++; $script:failedNames += $label
        return
    }
    $out = & $vvp $vvpFile 2>&1 | Out-String
    if ($out -match "PASS: 0 error") {
        Write-Host "[PASS] $label" -ForegroundColor Green
        $script:pass++
    } else {
        Write-Host "[FAIL] $label" -ForegroundColor Red
        $script:fail++; $script:failedNames += $label
        $out.Trim().Split("`n") | ForEach-Object { Write-Host "       $_" }
    }
}

Write-Host "==== 1. 公共测试台（tb/） ====" -ForegroundColor Cyan
Get-ChildItem "tb\*.v" | ForEach-Object {
    $mod = ([regex]::Match((Get-Content $_.FullName -Raw), "module\s+(\w+)")).Groups[1].Value
    Run-One $_.FullName $mod
}

Write-Host "==== 2. 个人认领指令自检台（members/13-邓阳博/） ====" -ForegroundColor Cyan
$myTb = Join-Path $scriptDir "tb_r2_13_sra_regress.v"
Run-One $myTb "tb_r2_13_sra_regress"

# 清理临时编译产物
Remove-Item -Recurse -Force $workDir -ErrorAction SilentlyContinue

Write-Host "==== 回归汇总：PASS=$pass  FAIL=$fail ====" -ForegroundColor Yellow
if ($fail -gt 0) {
    Write-Host "失败用例：$($failedNames -join ', ')" -ForegroundColor Red
    exit 1
}
exit 0
