# Run from this fpga/ folder:  quartus_sh -t setup_project.tcl   (then open the .qpf, compile, run the Power Analyzer)
project_new quartus_compression_zero_gated -overwrite
set_global_assignment -name FAMILY "Cyclone IV GX"
set_global_assignment -name DEVICE EP4CGX150DF31I7AD
set_global_assignment -name TOP_LEVEL_ENTITY zero_gated_sram
set_global_assignment -name VERILOG_INPUT_VERSION VERILOG_2001
set_global_assignment -name VERILOG_FILE ../hardware/verilog/sram_32b_w2048.v
set_global_assignment -name VERILOG_FILE ../hardware/verilog/zero_gated_sram.v
set_global_assignment -name SDC_FILE clock.sdc
set_global_assignment -name POWER_DEFAULT_INPUT_IO_TOGGLE_RATE "20%"
project_close
