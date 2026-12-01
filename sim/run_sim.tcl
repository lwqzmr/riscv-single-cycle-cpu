#==========================================================
# run_sim.tcl —— 不建工程，直接编译 + 仿真一个 testbench
#
# 用法（Vivado 2020.x 及以上）：
#   1) 打开 Vivado，在 Tcl Console 里：
#        cd {C:/Users/你的用户名/Desktop/riscv-single-cycle-cpu/sim}
#        source ./run_sim.tcl
#   2) 想跑别的 testbench：
#        source ./run_sim.tcl tb_alu
#   3) 命令行批处理：
#        vivado -mode batch -source run_sim.tcl -tclargs tb_cpu_top
#
# 注意：这是模板。器件型号按实验室板卡改（下面是 Basys3 的 xc7a35t）。
#      第一次用请先在 GUI 里手动跑通，再换成批量。
#==========================================================

# ---------- 1. 选 testbench ----------
set TOP tb_cpu_top
if {[info exists ::argv] && [llength $::argv] > 0} {
    set TOP [lindex $::argv 0]
}

# ---------- 2. 定位仓库根目录 ----------
set SIMDIR [file normalize [file dirname [info script]]]
set ROOT   [file normalize [file join $SIMDIR ..]]
puts "ROOT  = $ROOT"
puts "TOP   = $TOP"

# ---------- 3. 建内存工程（不落盘，不产生 .xpr / .cache） ----------
create_project -in_memory -part xc7a35tcpg236-1
set_property target_language Verilog [current_project]

# ---------- 4. 加文件 ----------
set RTL_FILES [glob -nocomplain [file join $ROOT rtl *.v]]
set TB_FILES  [glob -nocomplain [file join $ROOT tb  *.v]]

if {[llength $RTL_FILES] == 0} {
    puts "ERROR: rtl/ 里没有 .v 文件，先让同学提交模块。"
    return
}
if {[llength $TB_FILES] == 0} {
    puts "ERROR: tb/ 里没有 .v 文件，先写 testbench。"
    return
}

add_files -norecurse $RTL_FILES
add_files -fileset sim_1 -norecurse $TB_FILES

# ---------- 5. 指定仿真顶层 ----------
set_property top $TOP [get_filesets sim_1]
update_compile_order -fileset sim_1

# ---------- 6. 跑仿真 ----------
launch_simulation
run all

puts "=========================================="
puts "仿真结束。检查上面有没有 FAIL / x / z。"
puts "=========================================="
