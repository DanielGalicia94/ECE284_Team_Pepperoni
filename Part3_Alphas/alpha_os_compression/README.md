# alpha_os_compression: OS with zero-word compression (guard bits)

## Idea
In OS order, 71 of the 144 activation words (8 pixels x 4 bits) are all zero, mostly padding. `zero_gated_sram.v` wraps
`sram_32b_w2048` with one guard bit per word: a zero word only sets its guard bit and is not written, and reading it does
not enable the SRAM (0 is returned). Non-zero words are packed in order, which works because OS streams its memories in
order. `core.v` uses it for the activation and weight SRAMs; the corelet is unchanged.
`software/compression_analysis.py` compares the guard-word format with 2-symbol Huffman and run-length coding on the real data.

## Results
16/16 on trained, 4x4-pruned and random data.

| Data | Activation words stored / read | Weight words stored |
|---|---|---|
| Trained layer | 144 -> 73 (-49%) | 72 |
| 4x4-pruned layer | 144 -> 90 | 72 -> 36 |

| Storage vs raw 4-bit | Activation (trained) | Weight (trained) |
|---|---|---|
| Guard word (in RTL) | 54% | 103% |
| 2-symbol Huffman | 42% | 124% |
| Run-length (Eyeriss style) | 40% | 228% |

## How to run
```
cd hardware/sim
iverilog -o compiled -c filelist && vvp compiled
```
Other data: `vvp compiled +data=extra_data/pruned_4x4` or `+data=extra_data/random_testvectors`. Analysis: `cd software && python3 compression_analysis.py`.\nThe testbench prints "Data matched" for all 16 output pixels, "No error detected", and the cycle count
(first SRAM write to last psum store, the same span as the Part 1 Vanilla count).

## FPGA
Only `core.v` changes (the SRAM wrapper), so the corelet mapping is the same as `alpha_os_dataflow`.
`fpga/setup_project.tcl` maps `zero_gated_sram` alone if its cost is needed.
