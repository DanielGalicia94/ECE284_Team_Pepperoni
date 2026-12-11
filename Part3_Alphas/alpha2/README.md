# alpha2: Multi-core processing by kernel position

## Idea
The Part 1 layer (8 x 8 channels, 3 x 3 kernel) normally needs 9 passes, one per kernel position (kij). We split these positions over 3 identical copies of the Part 1 core: in round r, core c runs kij = 3r + c, so 3 rounds replace 9 passes. All cores get the same activations and share one instruction stream. Each core adds a fixed offset (its kernel column) to its psum read address and accumulates its own kij. One extra cycle per output pixel then adds the partial sums of cores 1 and 2 into core 0. No retraining is needed.

## Results
Every configuration passes all checks with 0 errors. The baseline is the Part 1 Vanilla core running its own testbench (`core_tb.v`): 1906 cycles, counted with the same rule as our testbench (from the first activation write to the idle cycle after the last ReLU write). Three cores take 724 cycles (2.63x). The design also supports 9 cores (one kij each, 330 cycles, 5.78x). With 1 core the hardware is the same as Part 1. It needs 16 fewer cycles only because `core_tb.v` spends one extra idle cycle per output pixel. The speedup stays below the core count because activation preload and per-pixel SFP cycles do not shrink.

| Design | Cores | Rounds per core | Cycles | Speedup over Vanilla |
|---|---|---|---|---|
| Part 1 Vanilla (`core_tb.v`) | 1 | 9 | 1906 | 1.00x |
| alpha2 | 1 | 9 | 1890 | 1.01x |
| alpha2 | 3 | 3 | 724 | 2.63x |
| alpha2 | 9 | 1 | 330 | 5.78x |

`hardware/sim/run_kij.sh` reproduces this table. It also runs the unmodified Part 1 testbench with a read-only cycle counter (`hardware/verilog/vanilla_cycle_mon.v`) to get the baseline.

## FPGA
`fpga/quartus_flow.tcl` maps `kij_multi_corelet` onto FPGA with Quartus Prime Lite 25.1, a 100 MHz clock and a 20% toggle rate. 9 cores miss 100 MHz (Fmax 82.8 MHz, limited by the reduction adder chain), so they run at 80 MHz. Ratios are relative to Vanilla. Total power is not compared because the Vanilla run uses 196 real I/O pins (59.1 mW I/O power) while alpha2 uses virtual pins. Reports are in `fpga/reports/`.

| Design | Cores | Logic elements | Fmax (slow 1200mV 100C) | Total power | Dynamic power |
|---|---|---|---|---|---|
| Part 1 Vanilla | 1 | 4,824 | 123.6 MHz (1.00x) | 277.5 mW | 99.3 mW (1.00x) |
| alpha2 | 1 | 4,950 | 126.2 MHz (1.02x) | 223.5 mW | 94.0 mW (0.95x) |
| alpha2 | 3 | 13,617 | 118.4 MHz (0.96x) | 327.0 mW | 197.0 mW (1.98x) |
| alpha2 | 9 (80 MHz) | 40,251 | 85.4 MHz (0.69x) | 547.3 mW | 416.2 mW (4.19x) |
