# alpha_os_double_buffer: OS with double buffering

## Idea
The OS schedule runs load, pass 0, drain, pass 1, drain one after another. Two kinds of double buffering overlap them:
- two activation SRAM banks with separate read and write ports (`act_mem_2bank.v`), so pass 1 loads while pass 0 computes;
  the instruction grows to 60 bits (`inst[59]` read enable, `inst[58:48]` read address);
- a shadow psum register `d_q` and its own drain path in every PE, so pass 0 drains while pass 1 computes. A "first step"
  bit (`inst[0]`) travels with execute through the skew, so each PE moves `c_q` to `d_q` in its own cycle.
Changed files: `act_mem_2bank.v` (new), `core.v`, `corelet.v`, `mac_tile.v`, `mac_row.v`, `mac_array.v`, `core_tb.v`.

`software/` holds the stimulus export script and describes the data sets.

## Results
16/16 on trained, random and pruned data. Deliberately mistimed schedules (drain 6 cycles early, "first" 1 cycle late)
give 5 and 8 errors, so the test checks the overlap timing.

| Design | Cycles | Speedup over Vanilla |
|---|---|---|
| alpha_os_dataflow | 443 | 4.30x |
| alpha_os_double_buffer | 257 | 7.42x |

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

| Parameter | alpha_os_dataflow | alpha_os_double_buffer |
|---|---|---|
| Fmax | 123.89 MHz | 120.90 MHz |
| Thermal dynamic power | 110.71 mW | 127.64 mW |
| Total logic elements | 5,469 | 7,424 |
| Total registers | 2,582 | 3,566 |
| TOPs/W | 0.143 | 0.121 |
| Energy per layer (core power x cycles x 10 ns) | 1.02 uJ | 0.64 uJ |
