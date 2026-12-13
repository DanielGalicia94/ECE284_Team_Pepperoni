# Structured Pruning Alpha

- **Idea:** Implement structured channel pruning on our trained model. Analyze the accuracies with different pruning configurations. Alter hardware to take advantage of pruned model in two ways: physical PE reduction and runtime channel masking. *Physical PE Reduction* lets us completely remove PEs that won't be used during convolution (pruned channels), works best for taking advantage of high structured pruning on a few layers (just the squeezed layer here). *Runtime channel masking* allows us to send a mask to the systolic array that disables switching on certain PEs, the mask is configurable during run time, multiple layers can use the same array with their own masks,  works best for taking advantage of weaker structured pruning across all layers. 
- **Type:**
Both Software (model pruning) and Hardware (PE reduction/Masking)
- **Files:**<br>**Structured Pruning (Software)**: <br>`software/VGG16_struct_prune.ipynb`: Main notebook for pruning model with adjustable configurations.
`software/psum_verify_struct.ipynb`: Verifying psums of model's after pruning and generating new stimulus files.
`software/export_stimulus_vectory.py`: Support script used by above notebook used to generate new stimulus files.
**Physical PE Reduction (Hardware):** <br>`hardware/verilog/`: Parameterized RTL design and testbench for physically reduced systolic arrays.<br>`hardware/sim/`: Simulation filelist, stimulus files, regression scripts, and reduced PE mapping verification. <br>**Runtime Masking (Hardware):**<br>`hardware/masking/verilog`: RTL design, testbench, stimulus files, and regression scripts for runtime channel masking.<br>`hardware/masking/sim`: Simulation filelist, stimulus files, regression scripts, and compact-mapping verification. <br>

- **How to Run:**<br>

**Structured Pruning:**
To view how the model was pruned and the pruning results, open the notebook VGG16_struct_prune.ipynb, the training logs were cleared, but the pruning methodology and results are still displayed.

**Physical PE Reduction:**

```bash
cd Part3_Alphas/alpha_struct_prune/hardware/sim
iveri filelist
irun
```

The default configuration is an 8×8 systolic array. Other dimensions can be tested by changing the row and column parameters.<br> To test a reduced 4×4 array:

```bash
iveri filelist "-Pcore_tb.row=4" "-Pcore_tb.col=4"
irun
```


  **Runtime Masking:**

```bash
cd Part3_Alphas/alpha_struct_prune/hardware/masking/sim
iveri filelist
irun
```

To enable four input and four output channels:

```bash
irun "+INPUT_MASK=0F" "+OUTPUT_MASK=0F"
```

The physical array remains 8×8, but only the selected channels participate

- **Result:**

**Structured Pruning (Software):**

| Prune Scope | Squeezed Dimensions | Channel Sparsity <br>(in scope) | Test Accuracy |
|---|---|---:|---:|
| Vanilla | (8, 8) | 0% | 92.54% |
| Squeezed Layer (only) | (4, 4) | 50% | 92.08% |
| Entire Model | (4, 4) | 50% | 75.43% |
| Squeezed Layer (only) | (1, 1) | 87.5% | 91.47% |
| Entire Model | (1, 1) | 87.5% | 25.44% |

**Physical PE Reduction (Hardware):**

| Metric | 8×8 (Base) | 4×4 | 2×2 | 1×1 |
|---|---:|---:|---:|---:|
| Total Cycles | 1,920 | 1,740 | 1,650 | 1,605 |
| Logic Elements | 4,824 | 1,499 | 499 | 199 |
| Frequency (MHz) | 123.59 | 124.64 | 134.79 | 164.10 |

**Runtime Maksing (Hardware):** <br>We couldn't measure the true reduction in dynamic power from reduced switching frequency on an actual input, but the code compiles and runs correctly. Since certain PEs are disabled and never switch during the verified testbenching, whereas those same PEs would be switching on a baseline model, we know there is a reduction.<br>
Both implementations verify hardware-generated partial sums against independently calculated golden references before and after ReLU.

Successful verification is indicated by:

No error detected <br>Project Completed ! ! <br>errors=0 

The baseline 8×8 configuration completes verification in 1,920 cycles with zero errors. A physically reduced 4×4 configuration reduces the instantiated PE count from 64 to 16, representing a 75% reduction in PE count.

The testbenches also report cycle counts for performance comparison across configurations.

