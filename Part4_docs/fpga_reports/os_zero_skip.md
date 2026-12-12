# Cyclone IV FPGA Mapping of alpha_os_zero_skip (also used by alpha_os_struct_prune)

Mapping `corelet` on EP4CGX150DF31I7AD, Quartus Prime 19.1, 100 MHz clock constraint (`clock.sdc`). Project script: `Part3_Alphas/alpha_os_zero_skip/fpga/setup_project.tcl`. Screenshot: `os_zero_skip_quartus.png`.

| Parameter | OS dataflow | OS + zero-skip |
|---|---|---|
| Clock constraint | 100 MHz | 100 MHz |
| Fmax | 123.89 MHz | 112.51 MHz |
| Switching Activity | 20% | 20% |
| PVT | ss-1.2V-100C | ss-1.2V-100C |
| Thermal Dynamic Power | 110.71 mW | 138.65 mW |
| Total Logic Elements | 5,469 | 6,731 |
| Total Registers | 2,582 | 2,710 |
| Total Operations | 8x8x2 = 128 | 8x8x2 = 128 |
| GOPs/s | 15.86 | 14.40 |
| TOPs/W | 0.143 | 0.104 |
| MACs performed (test layer) | 9,216 | 1,541 |

- The Power Analyzer uses a flat 20% toggle rate, so it cannot see the reduced switching from zero-skip; it only sees the added guard logic, which is why the estimated dynamic power goes up. In simulation, zero-skip cuts the MACs on the trained layer from 9,216 to 1,541 and multiplier input toggles from 18,384 to 9,886.
- alpha_os_struct_prune runs on this same RTL (pruned output channels become zero-weight columns that the zero-skip PEs keep idle), so it has no separate mapping. Its gain is in cycles: 263 for the 4x4-pruned layer instead of 443.
