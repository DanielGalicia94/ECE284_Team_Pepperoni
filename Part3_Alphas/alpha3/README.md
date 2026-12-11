# alpha3: OS + structured pruning with input-channel skipping (Ch.9 pp. 18-21, Ch.10 pp. 6-8)

- **Idea**: In OS the input channel is part of the time axis, so a pruned input channel removes 9 time steps per pass.
The controller finds input channels whose weights are all zero and never schedules them.
- **Type**: hardware + software
- **Files**: RTL = alpha2 (zero-skip), which also idles pruned output columns. `core_tb.v` (controller) builds the SRAM
layout and stream from the kept input channels only. `sim/` holds the team's 4x4-pruned layer (input channels
0,1,4,5 and output channels 1,2,5,7 removed); `software/vgg16_struct.ipynb` / `.pdf` is the pruning and fine-tuning notebook.
- **How to run**: `cd hardware/sim`, `iveri filelist`, `irun`. Other data sets: `vvp compiled +data=extra_data/<set>` (see `hardware/sim/extra_data/`). Extra data sets: `unpruned`, `pruned_1x1`, `random_testvectors`.
- **Result**: 4x4-pruned layer: accuracy 91.07% in the compact-model check (91.94% right after fine-tuning); 4 of 8 input channels kept, 36 instead of 72 steps per pass;
cycles 443 -> 263 (-41%); MACs 9,216 -> 360; SRAM reads 144 -> 72. 16/16 on pruned, 1x1-pruned, unpruned and random data.
- **FPGA**: same RTL as alpha2 (zero-skip), so same area and Fmax; energy per layer on the pruned data 0.68 uJ (vs 1.02 uJ for the OS baseline).
