# alpha_multicore_tile: Multi-core processing of a tiled layer

## Idea
We widen the squeezed layer `features[27]` to 16 input x 16 output channels (2 x 2 tiles of 8 x 8) and run it on 1, 2 or 4 identical copies of the Part 1 core. All cores share one instruction stream and run in lock-step. Cores split along output channels receive the same activations and need no communication. Cores split along input channels each produce a partial sum, which is added in one extra cycle per output pixel through a 2:1 mux into the neighbouring SFP. The Part 1 RTL is reused unchanged.

## Results
The 16x16 model reaches 92.33% test accuracy (8x8 model: 92.54%) with psum_recovered error 1.0e-6. Every configuration passes all checks with 0 errors. Four cores give a 3.84x speedup over one core. They finish this layer, four times the size of the Part 1 layer, in 1906 cycles, the same as the Part 1 Vanilla core needs for the 8x8 layer (same counting rule, see alpha_multicore_kij). The speedup stays below 4x because activation preload and per-pixel SFP cycles do not shrink.

| Config | Cores | Cycles | Speedup |
|---|---|---|---|
| NI=1 NO=1 | 1 | 7325 | 1.00x |
| NI=1 NO=2 (output-channel split) | 2 | 3699 | 1.98x |
| NI=2 NO=1 (input-channel split) | 2 | 3775 | 1.94x |
| NI=2 NO=2 | 4 | 1906 | 3.84x |

`hardware/sim/run_multicore.sh` reproduces this table. To run one configuration by hand (without `-P` the testbench uses NI=2 NO=2):

```
cd hardware/sim
iverilog -P multi_core_tb.NI=1 -P multi_core_tb.NO=1 -o compiled -c filelist && vvp compiled
iverilog -P multi_core_tb.NI=1 -P multi_core_tb.NO=2 -o compiled -c filelist && vvp compiled
iverilog -P multi_core_tb.NI=2 -P multi_core_tb.NO=1 -o compiled -c filelist && vvp compiled
iverilog -P multi_core_tb.NI=2 -P multi_core_tb.NO=2 -o compiled -c filelist && vvp compiled
```

## FPGA
`fpga/quartus_flow.tcl` maps `multi_corelet` onto FPGA with Quartus Prime Lite 25.1, a 100 MHz clock and a 20% toggle rate. All configurations meet 100 MHz. Ratios are relative to the single core version of this alpha instead of vanilla version. Reports are in `fpga/reports/`.

| Parameter | 1x1 (1 core) | 1x2 (2 cores) | 2x1 (2 cores) | 2x2 (4 cores) |
|---|---|---|---|---|
| Fmax | 126.23 MHz (1.00x) | 120.38 MHz (0.95x) | 122.19 MHz (0.97x) | 122.97 MHz (0.97x) |
| Switching Activity | 20% | 20% | 20% | 20% |
| PVT | ss-1.2V-100C | ss-1.2V-100C | ss-1.2V-100C | ss-1.2V-100C |
| Thermal Dynamic Power | 93.97 mW (1.00x) | 150.02 mW (1.60x) | 151.92 mW (1.62x) | 246.52 mW (2.62x) |
| Total Logic Elements | 4,950 | 9,246 | 9,241 | 17,786 |
| Total Registers | 2,352 | 4,328 | 4,328 | 8,280 |
| Total Operations | 8x8x2 = 128 | 2x8x8x2 = 256 | 2x8x8x2 = 256 | 4x8x8x2 = 512 |
| GOPs/s | 16.16 | 30.82 | 31.28 | 62.96 |
| TOPs/W | 0.172 | 0.205 | 0.206 | 0.255 |
