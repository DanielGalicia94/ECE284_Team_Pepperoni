# alpha5: OS + zero-word compression with guard bits (Ch.10 p. 3, Ch.9 pp. 22-24)

- **Idea**: 71 of the 144 OS activation words are all zero (mostly padding). A guard bit per word marks zero words;
they are not stored, and reading them does not enable the SRAM.
- **Type**: hardware + software
- **Files**: `zero_gated_sram.v` (new) wraps `sram_32b_w2048`: 256 guard bits, write and read pointers; non-zero words are
packed in order (OS streams its memories in order). `core.v` uses it for the activation and weight SRAMs.
`software/compression_analysis.py`: storage size of guard-word, 2-symbol Huffman and run-length coding on the real data.
- **How to run**: `cd hardware/sim`, `iveri filelist`, `irun`. Other data sets: `vvp compiled +data=extra_data/<set>` (see `hardware/sim/extra_data/`). Software: `cd software && python3 compression_analysis.py`.
- **Result**: Trained data: activation SRAM writes and reads 144 -> 73 (-49%). 4x4-pruned data: activation 144 -> 90,
weight words 72 -> 36. 16/16 on all data. Huffman / run-length shrink activations to 42% / 40% of raw but grow
dense weights to 124% / 228%, so the fixed-word guard scheme is the one built.
- **FPGA**: not mapped; this alpha changes only the SRAM wrapper in core.v, and the FPGA flow maps corelet.v.
