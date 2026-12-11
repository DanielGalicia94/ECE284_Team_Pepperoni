# alpha1: Multi-core processing of a tiled layer

## Idea
We widen the squeezed layer `features[27]` to 16 input x 16 output channels (2 x 2 tiles of 8 x 8) and run it on 1, 2 or 4 identical copies of the Part 1 core. All cores share one instruction stream and run in lock-step. Cores split along output channels receive the same activations and need no communication. Cores split along input channels each produce a partial sum, which is added in one extra cycle per output pixel through a 2:1 mux into the neighbouring SFP. The Part 1 RTL is reused unchanged.

## Results
The 16x16 model reaches 92.33% test accuracy (8x8 model: 92.54%) with psum_recovered error 1.0e-6. Every configuration passes all checks with 0 errors. Four cores give a 3.84x speedup over one core. They finish this layer, four times the size of the Part 1 layer, in 1906 cycles, the same as the Part 1 Vanilla core needs for the 8x8 layer (same counting rule, see alpha2). The speedup stays below 4x because activation preload and per-pixel SFP cycles do not shrink.

| Config | Cores | Cycles | Speedup |
|---|---|---|---|
| NI=1 NO=1 | 1 | 7325 | 1.00x |
| NI=1 NO=2 (output-channel split) | 2 | 3699 | 1.98x |
| NI=2 NO=1 (input-channel split) | 2 | 3775 | 1.94x |
| NI=2 NO=2 | 4 | 1906 | 3.84x |

## FPGA
`fpga/quartus_flow.tcl` maps `multi_corelet` onto FPGA with Quartus Prime Lite 25.1, a 100 MHz clock and a 20% toggle rate. All configurations meet 100 MHz. Ratios are relative to the single core version of this alpha instead of vanilla version. Reports are in `fpga/reports/`.

| Config | Cores | Logic elements | Fmax (slow 1200mV 100C) | Total power | Dynamic power |
|---|---|---|---|---|---|
| NI=1 NO=1 | 1 | 4,950 | 126.2 MHz (1.00x) | 223.5 mW (1.00x) | 94.0 mW |
| NI=1 NO=2 | 2 | 9,246 | 120.4 MHz (0.95x) | 279.8 mW (1.25x) | 150.0 mW |
| NI=2 NO=1 | 2 | 9,241 | 122.2 MHz (0.97x) | 281.7 mW (1.26x) | 151.9 mW |
| NI=2 NO=2 | 4 | 17,786 | 123.0 MHz (0.97x) | 376.7 mW (1.69x) | 246.5 mW |
