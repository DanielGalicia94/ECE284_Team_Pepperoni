# alpha2: OS + zero-skip PE (Ch.10 pp. 4-5)

- **Idea**: 83% of the 9,216 multiplies in this layer have a zero operand (padding and ReLU zeros). A 1-bit zero flag
travels with each activation and weight; when either is zero the PE skips the MAC.
- **Type**: hardware
- **Files**: `mac_tile.v`: flag ports `in_w_z/out_e_z`, `in_n_z/out_s_z`; a zero value is not written into `a_q`/`b_q`
(no switching); `do_mac = execute & ~a_z & ~b_z`; when skipping, both multiplier inputs are forced to 0
(operand isolation). `mac_row.v`, `mac_array.v`: zero detectors at the array edges and the flag chains.
- **How to run**: `cd hardware/sim`, `iveri filelist`, `irun`. Other data sets: `vvp compiled +data=extra_data/<set>` (see `hardware/sim/extra_data/`). 
- **Result**: 16/16 on trained, random and 4x4-pruned data. Trained data: MACs 9,216 -> 1,541 (-83%), multiplier-input bit
toggles 18,384 -> 9,886 (-46%), cycles unchanged (443). Cost: 2 flip-flops per PE.
- **FPGA**: Fmax 112.51 MHz, 6,731 logic elements, 2,710 registers, core dynamic 138.65 mW (`docs/quartus_zero_skip.png`). Quartus uses a fixed 20% toggle rate, so it shows the cost of the flag logic but not the data-dependent saving (-46% multiplier switching in simulation).
