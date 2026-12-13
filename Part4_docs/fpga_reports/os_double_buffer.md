# Cyclone IV FPGA Mapping of alpha_os_double_buffer

Mapping `corelet` on EP4CGX150DF31I7AD, Quartus Prime 19.1, 100 MHz clock constraint (`clock.sdc`). Project script: `Part3_Alphas/alpha_os_double_buffer/fpga/setup_project.tcl`. Screenshot: `os_double_buffer_quartus.png`.

| Parameter | OS dataflow | OS + double buffer |
|---|---|---|
| Clock constraint | 100 MHz | 100 MHz |
| Fmax | 123.89 MHz | 120.90 MHz |
| Switching Activity | 20% | 20% |
| PVT | ss-1.2V-100C | ss-1.2V-100C |
| Thermal Dynamic Power | 110.71 mW | 127.64 mW |
| Total Logic Elements | 5,469 | 7,424 |
| Total Registers | 2,582 | 3,566 |
| Total Operations | 8x8x2 = 128 | 8x8x2 = 128 |
| GOPs/s | 15.86 | 15.48 |
| TOPs/W | 0.143 | 0.121 |
| Cycles for the test layer | 443 | 257 |

- The extra ~1,000 registers are the shadow psum register `d_q` in every PE plus the second activation bank port logic.
- Peak efficiency drops slightly, but the layer finishes in 257 cycles instead of 443 because loading, computing and draining overlap, so energy per layer still falls (core dynamic power x cycles x 10 ns: 0.49 uJ vs 0.33 uJ).
- alpha_os_compression is not listed separately: its change (`zero_gated_sram` guard bits in the testbench memory model) is in the SRAM, which is outside the mapped `corelet`.
