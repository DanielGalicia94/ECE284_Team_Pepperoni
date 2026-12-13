# alpha_os_zero_skip/software

This alpha changes only the PE hardware; the data is the same as `alpha_os_dataflow`.

- `export_ece284_vectors.py`: writes the trained-layer files in `../hardware/sim/` (see `Part1_Vanilla/software`).
  The trained layer matters here: 83% of its multiplies have a zero operand (padding and ReLU zeros), which is what zero-skip removes.
- `../hardware/sim/extra_data/random_testvectors/`: random vectors with few zeros, to check that skipping never changes a result.
- `../hardware/sim/extra_data/pruned_4x4/`: the team's 4x4-pruned layer, where pruned output columns stay idle.
