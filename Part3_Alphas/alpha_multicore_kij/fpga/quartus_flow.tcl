# Quartus flow (synthesis, fit, timing, power) for alpha2 kij_multi_corelet on EP4CGX150DF31I7AD.
# Usage: quartus_sh -t quartus_flow.tcl <NK> [build_dir] [clock_period_ns]
load_package flow
load_package project

set args $quartus(args)
set NK [expr {[llength $args] > 0 ? [lindex $args 0] : 3}]
set here [file normalize [file dirname [info script]]]
if {[llength $args] > 1} { set build [file normalize [lindex $args 1]] } else { set build "$here/build" }
set rtl  [file normalize "$here/../hardware/verilog"]
set period [expr {[llength $args] > 2 ? [lindex $args 2] : 10.0}]
set mhz [format %g [expr {1000.0 / $period}]]
# non-default clocks add the frequency to the project name
set proj [format "alpha2_nk%d" $NK]
if {$period != 10.0} { append proj "_${mhz}MHz" }

file mkdir "$build/$proj"
cd "$build/$proj"
if {[project_exists $proj]} { project_open -revision $proj $proj } else { project_new -revision $proj $proj }

set_global_assignment -name FAMILY "Cyclone IV GX"
set_global_assignment -name DEVICE EP4CGX150DF31I7AD
set_global_assignment -name TOP_LEVEL_ENTITY kij_multi_corelet
set_global_assignment -name PROJECT_OUTPUT_DIRECTORY output_files
set_global_assignment -name NUM_PARALLEL_PROCESSORS ALL

proc add_generate {src dst} {
    set fh [open $src r]; set lines [split [read $fh] "\n"]; close $fh
    set out {}; set indent ""; set state 0
    foreach l $lines {
        if {$state == 0 && [regexp {^(\s*)for\s*\(.*\)\s*begin\s*:} $l -> indent]} {
            lappend out "${indent}generate"; set state 1
        }
        lappend out $l
        if {$state == 1 && [string trimright $l] eq "${indent}end"} {
            lappend out "${indent}endgenerate"; set state 2
        }
    }
    if {$state != 2} { error "add_generate: no module-level generate loop found in $src" }
    set fh [open $dst w]; puts -nonewline $fh [join $out "\n"]; close $fh
}
file mkdir "$build/$proj/rtl_generate"
foreach f {corelet.v l0.v mac_array.v mac_row.v mac_tile.v mac.v ofifo.v fifo_depth64.v sfp.v kij_multi_corelet.v} {
    if {[lsearch -exact {l0.v mac_array.v mac_row.v} $f] >= 0} {
        add_generate "$rtl/$f" "$build/$proj/rtl_generate/$f"
        set_global_assignment -name VERILOG_FILE "$build/$proj/rtl_generate/$f"
    } else {
        set_global_assignment -name VERILOG_FILE "$rtl/$f"
    }
}
set_parameter -name NK $NK

# clock constraint (default 100 MHz)
set sdc "$build/$proj/$proj.sdc"
set fh [open $sdc w]
puts $fh "create_clock -name clk -period [format %.3f $period] \[get_ports clk\]"
puts $fh "derive_clock_uncertainty"
close $fh
set_global_assignment -name SDC_FILE $sdc

# data ports as virtual pins
foreach p {inst l0_in sfp_in out fifo_out ofifo_valid} {
    set_instance_assignment -name VIRTUAL_PIN ON -to "${p}*"
}

# power at 20% toggle rate
set_global_assignment -name POWER_DEFAULT_INPUT_IO_TOGGLE_RATE "20%"
set_global_assignment -name POWER_DEFAULT_TOGGLE_RATE "20%"
set_global_assignment -name POWER_USE_INPUT_FILES OFF
set_global_assignment -name POWER_REPORT_SIGNAL_ACTIVITY ON
set_global_assignment -name POWER_REPORT_POWER_DISSIPATION ON

export_assignments

execute_module -tool map
execute_module -tool fit
# power analysis needs the assembler
execute_module -tool asm
execute_module -tool sta
execute_module -tool pow

project_close

# write the summary report
proc read_file {path} { set fh [open $path r]; set s [read $fh]; close $fh; return $s }
set out "$build/$proj/output_files"
file mkdir "$here/reports"
set fh [open "$here/reports/$proj.summary.txt" w]
puts $fh "alpha2 kij_multi_corelet NK=$NK cores, EP4CGX150DF31I7AD, clock constraint $mhz MHz, $quartus(version)\n"
puts $fh [read_file "$out/$proj.fit.summary"]
set keep 0
foreach line [split [read_file "$out/$proj.sta.rpt"] "\n"] {
    if {[string match "; *Model Fmax Summary*" $line]} { set keep 1; puts $fh "+--" }
    if {$keep} {
        if {[string trim $line] eq ""} { set keep 0; puts $fh "" } else { puts $fh $line }
    }
}
puts $fh [read_file "$out/$proj.pow.summary"]
close $fh
puts "Done: $here/reports/$proj.summary.txt"
