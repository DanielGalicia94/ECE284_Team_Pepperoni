# Cyclone IV FPGA Mapping of alpha2

`kij_multi_corelet` on EP4CGX150DF31I7AD, Quartus Prime Lite 25.1. Values are taken from the `alpha2_*.summary.txt` files in this folder.

| Parameter | 1 core | 3 cores | 9 cores |
|---|---|---|---|
| Clock constraint | 100 MHz | 100 MHz | 80 MHz |
| Fmax | 126.23 MHz | 118.41 MHz | 85.38 MHz |
| Switching Activity | 20% | 20% | 20% |
| PVT | ss-1.2V-100C | ss-1.2V-100C | ss-1.2V-100C |
| Thermal Dynamic Power | 93.97 mW | 197.04 mW | 416.20 mW |
| Total Logic Elements | 4,950 | 13,617 | 40,251 |
| Total Registers | 2,352 | 6,304 | 18,160 |
| Total Operations | 8x8x2 = 128 | 3x8x8x2 = 384 | 9x8x8x2 = 1,152 |
| GOPs/s | 16.16 | 45.47 | 98.36 |
| TOPs/W | 0.172 | 0.231 | 0.236 |

- The 9 cores varient cannot achieve 100 MHz, so it runs on Fmax = 82.77 MHz, please refer `alpha2_nk9.summary.txt` and our report for more detail, so the 80 MHz run is used.
