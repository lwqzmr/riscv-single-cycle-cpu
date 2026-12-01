#==========================================================
# run_sim.tcl —— 不建工程，直接用 xsim 命令行编译 + 仿真
#
# 用法（Vivado 2018.3 及以上均可）：
#   1) 打开 Vivado，在 Tcl Console 里：
#        cd D:/digital_electronics_final_lab/riscv-single-cycle-cpu/sim
#        source ./run_sim.tcl
#   2) 想跑别的 testbench：
#        source ./run_sim.tcl tb_cpu_w3_sum
#   3) 命令行批处理：
#        & "C:\AMDDesignTools\2026.1\Vivado\bin\vivado.bat" -mode batch `
#          -source run_sim.tcl -tclargs tb_cpu_top
#
# 为什么不用 launch_simulation：
#   Vivado 2026.1 对 create_project -in_memory 建的工程直接报
#   "The current project is in-memory. Please use Save Project As ..."，
#   2026 版已经不允许内存工程启动仿真。改用 xvlog/xelab/xsim 三段命令，
#   不落 .xpr、不产生工程目录，任何版本都能跑。
#
# 工作目录固定在仓库根目录：testbench 里的 "prog/xxx.hex" 才能读到。
# 跑完自动删 xsim.dir，仓库里只留一个 *.wdb（已被 .gitignore 挡住）。
#==========================================================

# ---------- 1. 选 testbench ----------
set TOP tb_cpu_top
if {[info exists ::argv] && [llength $::argv] > 0} {
    set TOP [lindex $::argv 0]
}

# ---------- 2. 定位仓库根目录 ----------
set SIMDIR [file normalize [file dirname [info script]]]
set ROOT   [file normalize [file join $SIMDIR ..]]
set OLDCWD [pwd]

puts "ROOT = $ROOT"
puts "TOP  = $TOP"

# ---------- 3. 切到根目录（hex 路径依赖它） ----------
cd $ROOT

set RTL_FILES [glob -nocomplain [file join $ROOT rtl *.v]]
set TB_FILES  [glob -nocomplain [file join $ROOT tb  *.v]]

if {[llength $RTL_FILES] == 0} {
    puts "ERROR: rtl/ 里没有 .v 文件。"
    cd $OLDCWD
    return
}
if {[llength $TB_FILES] == 0} {
    puts "ERROR: tb/ 里没有 .v 文件。"
    cd $OLDCWD
    return
}

if {[file exists xsim.dir]} {
    file delete -force xsim.dir
}

# ---------- 4. 编译 ----------
puts "---- xvlog 编译 [llength $RTL_FILES] 个 RTL + [llength $TB_FILES] 个 tb ----"
if {[catch {exec xvlog --nolog {*}$RTL_FILES {*}$TB_FILES} out]} {
    puts $out
    puts "ERROR: xvlog 编译失败，看上面第一条 error。"
    cd $OLDCWD
    return
}
puts $out

# ---------- 5. 展开 ----------
puts "---- xelab 展开 $TOP ----"
if {[catch {exec xelab --debug typical $TOP -s ${TOP}_snap --nolog} out]} {
    puts $out
    puts "ERROR: xelab 展开失败。"
    cd $OLDCWD
    return
}
puts $out

# ---------- 6. 仿真 ----------
puts "---- xsim 运行 ----"
if {[catch {exec xsim ${TOP}_snap --R --nolog --wdb ${TOP}.wdb} out]} {
    puts $out
    puts "ERROR: xsim 仿真非 0 退出，看上面的 FAIL。"
    cd $OLDCWD
    return
}
puts $out

# xsim 的退出码不反映 testbench 里的 PASS/FAIL，必须自己查文本
if {[string first "=== $TOP PASS: 0 error ===" $out] < 0} {
    puts "ERROR: 没看到 '=== $TOP PASS: 0 error ==='，仿真里有 FAIL 或根本没跑到检查点。"
    cd $OLDCWD
    return
}

# ---------- 7. 清理 ----------
file delete -force xsim.dir
cd $OLDCWD

puts "=========================================="
puts "仿真结束：上面应出现 '=== $TOP PASS: 0 error ==='"
puts "波形文件：$ROOT/$TOP.wdb（Vivado 里 File > Open Waveform 打开）"
puts "=========================================="
