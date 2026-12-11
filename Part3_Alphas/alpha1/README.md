# alpha1: Output-stationary (OS) dataflow

- **Idea**: Map the squeezed layer on an output-stationary 8x8 array instead of weight-stationary. Each PE keeps one 16-bit
partial sum and adds all 72 products (9 kernel positions x 8 input channels) in place. Rows = 8 output pixels,
columns = 8 output channels, time t = kij x 8 + ic; 2 passes cover the 16 output pixels.
- **Type**: hardware
- **Files**: Activations move east from L0; weights move south from an added input FIFO (a second `l0` instance, the IFIFO).
At the end of a pass, `drain` shifts the finished rows down into the OFIFO; the SFP applies ReLU only.
No kernel loading and no SFP accumulation; the psum SRAM receives only the 16 final words.
Changed vs WS: `mac_tile.v` (psum stays, drain path), `mac_row.v`, `mac_array.v`, `corelet.v` (IFIFO), `core.v`
(separate weight SRAM, 48-bit instruction), `sfp.v` (ReLU only), `core_tb.v` (OS schedule).
`docs/`: dataflow, corelet and core schematics, WS vs OS, testbench timing.
- **How to run**: `cd hardware/sim`, `iveri filelist`, `irun`. Other data sets: `vvp compiled +data=extra_data/<set>` (see `hardware/sim/extra_data/`). 
- **Result**: 16/16 on the trained layer and on random vectors; 443 cycles from the first SRAM write to the last psum store
(WS: 1905 over the same span, 4.3x more).
- **FPGA (corelet.v, EP4CGX150DF31I7AD, Quartus 19.1, slow corner, 20% input toggle rate)**: OS: Fmax 123.89 MHz, 5,469 logic elements, 2,582 registers, 12,288 memory bits, core dynamic 110.71 mW. WS baseline: 119.93 MHz, 5,269 LEs, 2,352 registers, 10,240 bits, 107.96 mW. Energy per layer (core power x cycles x 10 ns): OS 1.02 uJ vs WS 4.33 uJ. Screenshots in `docs/quartus_OS.png` and `docs/quartus_WS_baseline.png`.
