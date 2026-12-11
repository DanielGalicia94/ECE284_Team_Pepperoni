# alpha1: Multi-core processing of a tiled layer

## Idea
We widen the squeezed layer `features[27]` to 16 input x 16 output channels (2 x 2 tiles of 8 x 8) and run it on 1, 2 or 4 identical copies of the Part 1 core. All cores share one instruction stream and run in lock-step. Cores split along output channels receive the same activations and need no communication. Cores split along input channels each produce a partial sum, which is added in one extra cycle per output pixel through a 2:1 mux into the neighbouring SFP. The Part 1 RTL is reused unchanged.

## Results
The 16x16 model reaches 92.33% test accuracy (8x8 model: 92.54%) with psum_recovered error 1.0e-6. Every configuration passes all checks with 0 errors. Four cores give a 3.84x speedup: they finish a layer four times larger in about the same time (1906 cycles) that one core needs for the 8x8 layer (1890 cycles). The speedup stays below 4x because activation preload and per-pixel SFP cycles do not shrink.

| Config | Cores | Cycles | Speedup |
|---|---|---|---|
| NI=1 NO=1 | 1 | 7325 | 1.00x |
| NI=1 NO=2 (output-channel split) | 2 | 3699 | 1.98x |
| NI=2 NO=1 (input-channel split) | 2 | 3775 | 1.94x |
| NI=2 NO=2 | 4 | 1906 | 3.84x |
