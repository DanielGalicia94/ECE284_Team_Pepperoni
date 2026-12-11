# Quartus Prime 19.1 flow (map, fit, STA, power at 20% toggle rate) on EP4CGX150DF31I7AD.
# Run from Part4_docs/fpga/: quartus_sh -t quartus_flow.tcl corelet, or quartus_sh -t quartus_flow.tcl multi_corelet <NI> <NO>
# All data ports are virtual pins in every configuration, because the multi-core tops exceed the device I/O.
# Fmax is in <proj>/output_files/<proj>.sta.rpt (slow corner), power in <proj>.pow.rpt. Not yet run in Quartus.
load_package flow
load_package project

set top [lindex $argv 0]
if {$top eq ""} { set top corelet }
set NI [expr {[llength $argv] > 1 ? [lindex $argv 1] : 1}]
set NO [expr {[llength $argv] > 2 ? [lindex $argv 2] : 1}]

if {$top eq "corelet"} {
    set proj corelet_1core
} else {
    set proj [format "multi_corelet_%dx%d" $NI $NO]
}

set here [file normalize [file dirname [info script]]]
# RTL comes from the self-contained hardware folders of the submission layout
if {$top eq "corelet"} {
    set rtl [file normalize "$here/../../Part1_Vanilla/hardware/verilog"]
} else {
    set rtl [file normalize "$here/../../Part3_Alphas/alpha1/hardware/verilog"]
}
file mkdir "$here/$proj"
cd "$here/$proj"

if {[project_exists $proj]} { project_open -revision $proj $proj } else { project_new -revision $proj $proj }

set_global_assignment -name FAMILY "Cyclone IV GX"
set_global_assignment -name DEVICE EP4CGX150DF31I7AD
set_global_assignment -name TOP_LEVEL_ENTITY $top
set_global_assignment -name PROJECT_OUTPUT_DIRECTORY output_files

foreach f {corelet.v l0.v mac_array.v mac_row.v mac_tile.v mac.v ofifo.v fifo_depth64.v sfp.v} {
    set_global_assignment -name VERILOG_FILE "$rtl/$f"
}
if {$top eq "multi_corelet"} {
    set_global_assignment -name VERILOG_FILE "$rtl/multi_corelet.v"
    set_parameter -name NI $NI
    set_parameter -name NO $NO
}

# timing constraint (100 MHz target; Fmax is read from the STA report)
set sdc "$here/$proj/$proj.sdc"
set fh [open $sdc w]
puts $fh "create_clock -name clk -period 10.000 \[get_ports clk\]"
puts $fh "derive_clock_uncertainty"
close $fh
set_global_assignment -name SDC_FILE $sdc

# all data ports virtual
foreach p {inst l0_in sfp_in out fifo_out ofifo_valid} {
    set_instance_assignment -name VIRTUAL_PIN ON -to "${p}*"
}

# power: 20% activity factor
set_global_assignment -name POWER_DEFAULT_INPUT_IO_TOGGLE_RATE "20%"
set_global_assignment -name POWER_DEFAULT_TOGGLE_RATE "20%"
set_global_assignment -name POWER_USE_INPUT_FILES OFF
set_global_assignment -name POWER_REPORT_SIGNAL_ACTIVITY ON
set_global_assignment -name POWER_REPORT_POWER_DISSIPATION ON

export_assignments

execute_module -tool map
execute_module -tool fit
execute_module -tool sta
execute_module -tool pow

project_close
puts "Done: $here/$proj/output_files"
