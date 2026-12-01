#==========================================================
# attach_to_vivado.tcl
#   把仓库里的 rtl/*.v 与 tb/*.v **引用**进 Vivado 工程，并设好顶层。
#
# 关键原则：add_files 是"引用"，不是"复制"。
#   仓库里永远只有一份 .v，Vivado 只是浏览器。
#   一旦勾了 "Copy sources into project"，就会变成两份真源，git 管不住。
#
# 用法 A（GUI）：Vivado 里 Tools -> Run Tcl Script -> 选本文件
# 用法 B（批处理）：
#   & "C:\AMDDesignTools\2026.1\Vivado\bin\vivado.bat" -mode batch -source attach_to_vivado.tcl
#
# 可重复运行：已经在工程里的文件会跳过，不会重复添加。
# 注：控制台输出统一用 ASCII，因为 Windows 版 Vivado 按 GBK 读 Tcl，
#     中文 puts 会显示成乱码（注释乱码不影响阅读，在编辑器里是正常的）。
#==========================================================

set PROJ "D:/digital_electronics_final_lab/final_lab/final_lab.xpr"

set SIMDIR [file normalize [file dirname [info script]]]
set ROOT   [file normalize [file join $SIMDIR ..]]
set RTLDIR [file join $ROOT rtl]
set TBDIR  [file join $ROOT tb]

puts "=============================================="
puts "REPO ROOT : $ROOT"
puts "PROJECT   : $PROJ"
puts "=============================================="

if {![file exists $PROJ]} {
    puts "ERROR: project file not found: $PROJ"
    return
}

open_project $PROJ
set_property target_language Verilog [current_project]

# ---------- 只在文件不存在时才添加 ----------
proc add_if_new {fs file} {
    if {[llength [get_files -quiet $file]] == 0} {
        add_files -norecurse -fileset $fs $file
        puts "  + added   : $file"
        return 1
    } else {
        puts "  = present : $file"
        return 0
    }
}

# ---------- 1. 设计源文件（9 个 .v） ----------
puts ""
puts "--- sources_1 ---"
set rtl_files [lsort [glob -nocomplain [file join $RTLDIR *.v]]]
if {[llength $rtl_files] == 0} {
    puts "ERROR: no .v in rtl/"
    close_project
    return
}
foreach f $rtl_files {
    add_if_new sources_1 $f
}
set_property top cpu_top [get_filesets sources_1]
update_compile_order -fileset sources_1

# ---------- 2. 仿真源文件（tb） ----------
puts ""
puts "--- sim_1 ---"
set tb_files [lsort [glob -nocomplain [file join $TBDIR *.v]]]
if {[llength $tb_files] == 0} {
    puts "ERROR: no .v in tb/"
    close_project
    return
}
foreach f $tb_files {
    add_if_new sim_1 $f
}
set_property top tb_cpu_top [get_filesets sim_1]
update_compile_order -fileset sim_1

# ---------- 3. 自检：确认是引用而不是副本 ----------
puts ""
puts "--- self check ---"
set bad 0
foreach f [get_files -of_objects [get_filesets sources_1]] {
    if {[string match "*final_lab.srcs*" $f]} {
        puts "ERROR: copied into project dir, should be reference: $f"
        incr bad
    }
}
foreach f [get_files -of_objects [get_filesets sim_1]] {
    if {[string match "*final_lab.srcs*" $f]} {
        puts "ERROR: copied into project dir, should be reference: $f"
        incr bad
    }
}
if {$bad == 0} {
    puts "OK: all sources point to the repo, no copy inside the project"
}
puts "design top : [get_property top [get_filesets sources_1]]"
puts "sim top    : [get_property top [get_filesets sim_1]]"

close_project
puts ""
puts "DONE."
