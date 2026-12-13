# Creates the Quartus project for: OS + zero-skip corelet (also the RTL of structured pruning)
# Run from this fpga/ folder:  quartus_sh -t setup_project.tcl   (then open the .qpf, compile, run the Power Analyzer)
project_new quartus_zero_skip -overwrite
set_global_assignment -name FAMILY "Cyclone IV GX"
set_global_assignment -name DEVICE EP4CGX150DF31I7AD
set_global_assignment -name TOP_LEVEL_ENTITY corelet
set_global_assignment -name VERILOG_INPUT_VERSION VERILOG_2001
set_global_assignment -name VERILOG_FILE ../hardware/verilog/corelet.v
set_global_assignment -name VERILOG_FILE ../hardware/verilog/fifo_depth64.v
set_global_assignment -name VERILOG_FILE ../hardware/verilog/l0.v
set_global_assignment -name VERILOG_FILE ../hardware/verilog/mac.v
set_global_assignment -name VERILOG_FILE ../hardware/verilog/mac_array.v
set_global_assignment -name VERILOG_FILE ../hardware/verilog/mac_row.v
set_global_assignment -name VERILOG_FILE ../hardware/verilog/mac_tile.v
set_global_assignment -name VERILOG_FILE ../hardware/verilog/ofifo.v
set_global_assignment -name VERILOG_FILE ../hardware/verilog/sfp.v
set_global_assignment -name SDC_FILE clock.sdc
set_global_assignment -name POWER_DEFAULT_INPUT_IO_TOGGLE_RATE "20%"
set_instance_assignment -name VIRTUAL_PIN ON -to out[*]
set_instance_assignment -name VIRTUAL_PIN ON -to fifo_out[*]
set_instance_assignment -name VIRTUAL_PIN ON -to ofifo_valid
project_close
