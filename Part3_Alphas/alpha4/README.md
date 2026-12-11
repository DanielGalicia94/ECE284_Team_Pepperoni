# alpha4: OS + double buffering (Ch.9 pp. 2-4)

- **Idea**: Overlap loading, computing and draining. Two activation SRAM banks let pass 1 load while pass 0 computes;
a shadow psum register in each PE lets pass 0 drain while pass 1 computes.
- **Type**: hardware
- **Files**: `act_mem_2bank.v` (new): two 1024-word banks, separate read and write ports. `core.v`: 60-bit instruction
(`inst[59]` read enable, `inst[58:48]` read address). `mac_tile.v`: shadow register `d_q`, separate drain chain
`in_d/out_d`; `inst[0]` = "first step of a pass" travels with execute through the skew, so each PE swaps
`c_q -> d_q` at the right cycle. `mac_row.v`, `mac_array.v`, `corelet.v`: drain chain and `inst[0]`.
`core_tb.v`: one continuous 144-step stream.
- **How to run**: `cd hardware/sim`, `iveri filelist`, `irun`. Other data sets: `vvp compiled +data=extra_data/<set>` (see `hardware/sim/extra_data/`). 
- **Result**: Cycles 443 -> 257 (-42%); 16/16 on trained, random and pruned data. Deliberately broken schedules are caught
(drain 6 cycles early: 5 errors; "first" one cycle late: 8 errors).
- **FPGA**: Fmax 120.90 MHz, 7,424 logic elements, 3,566 registers, core dynamic 127.64 mW (`docs/quartus_double_buffer.png`); energy per layer 0.64 uJ (vs 1.02 uJ for the OS baseline).
