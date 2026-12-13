# alpha_os_struct_prune/software

| File | What it is |
|---|---|
| `vgg16_struct.ipynb` / `.pdf` | 4x4 structured pruning of features[27] (input channels 0,1,4,5 and output channels 1,2,5,7 removed) and fine-tuning. The 91.07% in this notebook is a separate compact-model check. |
| `psum_verify_struct.ipynb` / `.pdf` | Loads the fine-tuned 4x4 checkpoint (`final_model_struct_checkpoints_4x4`), test accuracy **91.94%** (9194/10000), psum_recovered vs the next layer's input (max error 5.5e-7, below 1e-5 and 1e-3), and exports the stimulus files used in `../hardware/sim/`. |
