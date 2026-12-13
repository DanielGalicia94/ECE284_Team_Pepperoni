# alpha_os_dataflow: Output-stationary (OS) dataflow

## Idea
The Part 1 layer (8 x 8 channels, 3 x 3 kernel, 4 x 4 output) is mapped with an output-stationary dataflow instead of
weight-stationary. Each PE keeps one 16-bit partial sum: rows are 8 output pixels, columns are the 8 output channels,
and time is t = kij*8 + ic (72 steps per pass, 2 passes for the 16 output pixels). Activations move east from L0 and
weights move south from an added input FIFO (a second `l0` instance, the IFIFO). All 72 products of an output are added
inside the PE, so there is no kernel loading and no SFU accumulation. At the end of a pass, `drain` shifts the finished
rows into the OFIFO, and the SFU applies only ReLU; the psum SRAM receives only the 16 final words.

Changed vs. Vanilla: `mac_tile.v` (psum stays, drain path), `mac_row.v` / `mac_array.v` (weights from the top, drain),
`corelet.v` (IFIFO), `core.v` (separate weight SRAM, 48-bit instruction), `sfp.v` (ReLU only), `core_tb.v` (OS order and schedule).
`docs/` has the dataflow, corelet and core schematics, WS vs OS, and the testbench timing.

`software/` holds the stimulus export script and explains where the test data comes from.

## Results
16/16 on the trained layer and on random vectors (`hardware/sim/extra_data/random_testvectors`).

| Design | Cycles | Speedup over Vanilla |
|---|---|---|
| Part 1 Vanilla | 1906 | 1.00x |
| alpha_os_dataflow | 443 | 4.30x |

## How to run
```
cd hardware/sim
iverilog -o compiled -c filelist && vvp compiled
```
Random vectors: `vvp compiled +data=extra_data/random_testvectors`.\nThe testbench prints "Data matched" for all 16 output pixels, "No error detected", and the cycle count
(first SRAM write to last psum store, the same span as the Part 1 Vanilla count).

## FPGA
`fpga/setup_project.tcl` creates the Quartus Prime 19.1 project for `corelet.v` (EP4CGX150DF31I7AD, 10 ns clock in `fpga/clock.sdc`,
20% input toggle rate): `cd fpga && quartus_sh -t setup_project.tcl`, then compile and run the Power Analyzer. Screenshots are in `fpga/reports/`.

| Parameter | Part 1 Vanilla | alpha_os_dataflow |
|---|---|---|
| Fmax (slow 1200 mV 100 C) | 123.59 MHz | 123.89 MHz |
| Thermal dynamic power | 99.30 mW | 110.71 mW |
| Total logic elements | 4,824 | 5,469 |
| Total registers | 2,352 | 2,582 |
| Memory bits | 10,240 | 12,288 (+ IFIFO) |
| GOPs/s (128 x Fmax) | 15.82 | 15.86 |
| TOPs/W | 0.159 | 0.143 |

`fpga/reports/quartus_WS_baseline_rerun.png` is a rerun of the Vanilla corelet with the same settings as the OS run
(119.93 MHz, 107.96 mW dynamic, 5,269 logic elements).
