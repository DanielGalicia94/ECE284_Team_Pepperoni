# alpha_os_struct_prune: OS with structured pruning and channel skipping

## Idea
In OS the input channel is part of the time axis (t = kij*8 + ic). If an input channel's weights are zero for every
output channel, its 9 time steps add nothing, so the controller (`core_tb.v`) never schedules them: no SRAM read, no
FIFO write, no PE cycle. Pruned output channels are columns of zero weights, which the zero-skip PEs keep idle.
The RTL is `alpha_os_zero_skip`; only the controller changes. `hardware/sim` holds the team's 4x4-pruned layer
(input channels 0,1,4,5 and output channels 1,2,5,7 removed), exported by `psum_verify_struct.ipynb` from the fine-tuned
checkpoint (test accuracy 91.94%, psum error 5.5e-7). `software/vgg16_struct.ipynb` is the pruning and fine-tuning notebook.

## Results
16/16 on the 4x4-pruned, 1x1-pruned, unpruned and random data.

| Design (4x4-pruned layer) | Steps per pass | Cycles | Speedup over Vanilla | MACs done |
|---|---|---|---|---|
| alpha_os_dataflow | 72 | 443 | 4.30x | 9,216 |
| alpha_os_struct_prune | 36 | 263 | 7.25x | 360 |

Activation and weight SRAM reads also drop from 144 to 72.

## How to run
```
cd hardware/sim
iverilog -o compiled -c filelist && vvp compiled
```
Other data: `vvp compiled +data=extra_data/<unpruned | pruned_1x1 | random_testvectors>`.\nThe testbench prints "Data matched" for all 16 output pixels, "No error detected", and the cycle count
(first SRAM write to last psum store, the same span as the Part 1 Vanilla count).

## FPGA
Same RTL as `alpha_os_zero_skip` (112.51 MHz, 138.65 mW thermal dynamic power, 6,731 logic elements), so no separate mapping.
