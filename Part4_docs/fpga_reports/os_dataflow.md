# Cyclone IV FPGA Mapping of alpha_os_dataflow

Mapping `corelet` (8x8 array) on EP4CGX150DF31I7AD, Quartus Prime 19.1, 100 MHz clock constraint (`clock.sdc`). Project script: `Part3_Alphas/alpha_os_dataflow/fpga/setup_project.tcl`. Screenshots: `os_dataflow_quartus.png` (OS) and `os_dataflow_ws_baseline_rerun_quartus.png` (weight-stationary Vanilla rerun with the same settings).

| Parameter | WS Vanilla (rerun) | OS dataflow |
|---|---|---|
| Clock constraint | 100 MHz | 100 MHz |
| Fmax | 119.93 MHz | 123.89 MHz |
| Switching Activity | 20% | 20% |
| PVT | ss-1.2V-100C | ss-1.2V-100C |
| Thermal Dynamic Power | 107.96 mW | 110.71 mW |
| Total Logic Elements | 5,269 | 5,469 |
| Total Registers | 2,352 | 2,582 |
| Total Memory Bits | 10,240 | 12,288 |
| Total Operations | 8x8x2 = 128 | 8x8x2 = 128 |
| GOPs/s | 15.35 | 15.86 |
| TOPs/W | 0.142 | 0.143 |
| Cycles for the test layer | 1,906 | 443 |

- GOPs/s = operations per cycle x Fmax; TOPs/W = GOPs/s / thermal dynamic power (same method as the other FPGA reports in this folder).
- OS keeps the peak throughput of WS but finishes the test layer in 443 cycles instead of 1,906 (4.3x fewer), because partial sums stay in the PEs and are drained once per pass instead of being written back to the PSUM SRAM for every kij.
- The extra 200 logic elements and 230 registers come from the IFIFO and the per-PE psum drain path.
