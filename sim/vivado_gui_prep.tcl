#==========================================================
# vivado_gui_prep.tcl —— 图形界面跑仿真前的准备
#
# 背景：在 Vivado 里点 Run Simulation 时，xsim 的工作目录是
#   <工程>.sim/sim_1/behav/xsim
# 而 testbench 里写的是相对路径 "prog/xxx.hex"，会找不到文件，
# 读不到程序就会全场 0，看起来像 CPU 坏了。
#
# 本脚本由工程的 XSIM.COMPILE.TCL.PRE 属性自动调用：
# 把仓库 prog/*.hex 复制到当前仿真目录下，不改任何 RTL/tb。
#==========================================================

set here [pwd]
set projdir [get_property DIRECTORY [current_project]]

# 工程可能放在仓库里，也可能放在仓库旁边，按顺序找第一个存在的 prog 目录
set candidates [list \
    [file normalize [file join $projdir .. riscv-single-cycle-cpu prog]] \
    [file normalize [file join $projdir .. .. riscv-single-cycle-cpu prog]] \
    [file normalize [file join $projdir .. .. .. riscv-single-cycle-cpu prog]]]

set srcdir ""
foreach c $candidates {
    if {[file isdirectory $c]} { set srcdir $c; break }
}

if {$srcdir eq ""} {
    puts "WARNING: 找不到 prog 目录，仿真会读到全 0。候选路径：$candidates"
    return
}

file mkdir [file join $here prog]
foreach f [glob -nocomplain [file join $srcdir *.hex]] {
    file copy -force $f [file join $here prog [file tail $f]]
}

set n [llength [glob -nocomplain [file join $here prog *.hex]]]
puts "vivado_gui_prep: 从 $srcdir 准备了 $n 个 hex 到 [file join $here prog]"
