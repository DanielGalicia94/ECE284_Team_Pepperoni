# alpha_os_zero_skip: OS with a zero-skip PE

## Idea
83% of the 9,216 multiplies in this layer have a zero operand (padding and ReLU zeros). A 1-bit zero flag (guard bit)
travels with each activation (east) and weight (south). If either operand is zero, the PE skips the MAC: `a_q`/`b_q`/`c_q`
hold, and both multiplier inputs are forced to 0 (operand isolation), so the multiplier and adder do not switch either.
Built on `alpha_os_dataflow`; changed files: `mac_tile.v`, `mac_row.v`, `mac_array.v`. The testbench also counts MACs,
bit toggles and SRAM accesses (simulation only, under `ifdef ACT_COUNT`).

`software/` holds the stimulus export script and describes the three data sets.

## Results
16/16 on trained, random and 4x4-pruned data.

| Design | Cycles | MACs done | Multiplier-input bit toggles |
|---|---|---|---|
| alpha_os_dataflow | 443 | 9,216 | 18,384 |
| alpha_os_zero_skip | 443 | 1,541 (-83%) | 9,886 (-46%) |

A systolic array moves all PEs together, so skipping saves activity, not cycles.

## How to run
```
cd hardware/sim
iverilog -o compiled -c filelist && vvp compiled
```
Other data: `vvp compiled +data=extra_data/random_testvectors` or `+data=extra_data/pruned_4x4`.\nThe testbench prints "Data matched" for all 16 output pixels, "No error detected", and the cycle count
(first SRAM write to last psum store, the same span as the Part 1 Vanilla count).

## FPGA
`fpga/setup_project.tcl` creates the Quartus Prime 19.1 project for `corelet.v` (EP4CGX150DF31I7AD, 10 ns clock in `fpga/clock.sdc`,
20% input toggle rate): `cd fpga && quartus_sh -t setup_project.tcl`, then compile and run the Power Analyzer. Screenshots are in `fpga/reports/`.

| Parameter | alpha_os_dataflow | alpha_os_zero_skip |
|---|---|---|
| Fmax | 123.89 MHz | 112.51 MHz |
| Thermal dynamic power | 110.71 mW | 138.65 mW |
| Total logic elements | 5,469 | 6,731 |
| Total registers | 2,582 | 2,710 |
| TOPs/W | 0.143 | 0.104 |

Quartus uses a fixed 20% toggle rate, so it shows the cost of the flag logic but not the data-dependent saving
(-46% multiplier switching in simulation).
