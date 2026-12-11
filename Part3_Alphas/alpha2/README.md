# alpha2: Multi-core processing by kernel position

## Idea
The Part 1 layer (8 x 8 channels, 3 x 3 kernel) normally needs 9 passes, one per kernel position (kij). We split these positions over 3 identical copies of the Part 1 core: in round r, core c runs kij = 3r + c, so 3 rounds replace 9 passes. All cores get the same activations and share one instruction stream. Each core adds a fixed offset (its kernel column) to its psum read address and accumulates its own kij. One extra cycle per output pixel then adds the partial sums of cores 1 and 2 into core 0. No retraining is needed.

## Results
Every configuration passes all checks with 0 errors. Three cores take 724 cycles instead of 1890 (2.61x). The design also supports 9 cores (one kij each, 5.73x). The speedup stays below the core count because activation preload and per-pixel SFP cycles do not shrink.

| Cores | Rounds per core | Cycles | Speedup |
|---|---|---|---|
| 1 | 9 | 1890 | 1.00x |
| 3 | 3 | 724 | 2.61x |
| 9 | 1 | 330 | 5.73x |
