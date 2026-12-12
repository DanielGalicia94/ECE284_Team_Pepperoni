# Cyclone IV FPGA Mapping of alpha_multicore_tile

Mapping `multi_corelet` on EP4CGX150DF31I7AD, using Quartus Prime Lite 25.1, 100 MHz clock constraint. Values are taken from the `alpha1_*.summary.txt` files in this folder.

| Parameter | 1x1 (1 core) | 1x2 (2 cores) | 2x1 (2 cores) | 2x2 (4 cores) |
|---|---|---|---|---|
| Fmax | 126.23 MHz | 120.38 MHz | 122.19 MHz | 122.97 MHz |
| Switching Activity | 20% | 20% | 20% | 20% |
| PVT | ss-1.2V-100C | ss-1.2V-100C | ss-1.2V-100C | ss-1.2V-100C |
| Thermal Dynamic Power | 93.97 mW | 150.02 mW | 151.92 mW | 246.52 mW |
| Total Logic Elements | 4,950 | 9,246 | 9,241 | 17,786 |
| Total Registers | 2,352 | 4,328 | 4,328 | 8,280 |
| Total Operations | 8x8x2 = 128 | 2x8x8x2 = 256 | 2x8x8x2 = 256 | 4x8x8x2 = 512 |
| GOPs/s | 16.16 | 30.82 | 31.28 | 62.96 |
| TOPs/W | 0.172 | 0.205 | 0.206 | 0.255 |
