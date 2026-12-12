# alpha_multicore_kij: Multi-core processing by kernel position

## Idea
The Part 1 layer (8 x 8 channels, 3 x 3 kernel) normally needs 9 passes, one per kernel position (kij). We split these positions over 3 identical copies of the Part 1 core: in round r, core c runs kij = 3r + c, so 3 rounds replace 9 passes. All cores get the same activations and share one instruction stream. Each core adds a fixed offset (its kernel column) to its psum read address and accumulates its own kij. One extra cycle per output pixel then adds the partial sums of cores 1 and 2 into core 0. No retraining is needed.

## Results
Every configuration passes all checks with 0 errors. The baseline is the Part 1 Vanilla core running its own testbench (`core_tb.v`): 1906 cycles, counted with the same rule as our testbench (from the first activation write to the idle cycle after the last ReLU write). Three cores take 724 cycles (2.63x). The design also supports 9 cores (one kij each, 330 cycles, 5.78x). With 1 core the hardware is the same as Part 1. It needs 16 fewer cycles only because `core_tb.v` spends one extra idle cycle per output pixel. The speedup stays below the core count because activation preload and per-pixel SFP cycles do not shrink.

| Design | Cores | Rounds per core | Cycles | Speedup over Vanilla |
|---|---|---|---|---|
| Part 1 Vanilla (`core_tb.v`) | 1 | 9 | 1906 | 1.00x |
| alpha_multicore_kij | 1 | 9 | 1890 | 1.01x |
| alpha_multicore_kij | 3 | 3 | 724 | 2.63x |
| alpha_multicore_kij | 9 | 1 | 330 | 5.78x |

`hardware/sim/run_kij.sh` reproduces the alpha_multicore_kij rows of this table. To run one configuration by hand (without `-P` the testbench uses NK=3):

```
cd hardware/sim
iverilog -P kij_multi_core_tb.NK=1 -o compiled -c filelist && vvp compiled
iverilog -P kij_multi_core_tb.NK=3 -o compiled -c filelist && vvp compiled
iverilog -P kij_multi_core_tb.NK=9 -o compiled -c filelist && vvp compiled
```

## FPGA
`fpga/quartus_flow.tcl` maps `kij_multi_corelet` onto FPGA with Quartus Prime Lite 25.1, a 100 MHz clock and a 20% toggle rate. 9 cores miss 100 MHz (Fmax 82.8 MHz, limited by the reduction adder chain), so they run at 80 MHz. Ratios are relative to Vanilla. Reports are in `fpga/reports/`.

| Parameter | Part 1 Vanilla | 1 core | 3 cores | 9 cores (80 MHz) |
|---|---|---|---|---|
| Fmax | 123.59 MHz (1.00x) | 126.23 MHz (1.02x) | 118.41 MHz (0.96x) | 85.38 MHz (0.69x) |
| Switching Activity | 20% | 20% | 20% | 20% |
| PVT | ss-1.2V-100C | ss-1.2V-100C | ss-1.2V-100C | ss-1.2V-100C |
| Thermal Dynamic Power | 99.30 mW (1.00x) | 93.97 mW (0.95x) | 197.04 mW (1.98x) | 416.20 mW (4.19x) |
| Total Logic Elements | 4,824 | 4,950 | 13,617 | 40,251 |
| Total Registers | 2,352 | 2,352 | 6,304 | 18,160 |
| Total Operations | 8x8x2 = 128 | 8x8x2 = 128 | 3x8x8x2 = 384 | 9x8x8x2 = 1,152 |
| GOPs/s | 15.82 | 16.16 | 45.47 | 98.36 |
| TOPs/W | 0.159 | 0.172 | 0.231 | 0.236 |
