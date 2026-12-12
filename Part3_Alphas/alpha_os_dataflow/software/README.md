# alpha_os_dataflow/software

This alpha changes only the hardware; the data comes from the Part 1 model.

- `export_ece284_vectors.py`: writes `activation.txt`, `weight_kij0..8.txt` and `psum.txt` for the squeezed layer
  features[27] of the trained 4-bit VGG16 (92.54%), as in `Part1_Vanilla/software`.
  `../hardware/sim/` holds its output for the trained layer. The OS testbench reads these files in the
  Part 1 (WS) format and rearranges them into OS order itself, so no OS-specific export is needed.
- `../hardware/sim/extra_data/random_testvectors/`: random vectors with few zeros, as a second check.

Regenerate (in the Part 1 notebook, after `verify_psum_recovered`):
```python
from export_ece284_vectors import export_vectors
export_vectors(results['x_int'][0], results['w_int'], output_dir='../hardware/sim', psum_int=results['psum_int'][0])
```
