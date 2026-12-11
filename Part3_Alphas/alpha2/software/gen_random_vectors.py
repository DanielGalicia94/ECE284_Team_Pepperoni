"""Random bring-up vectors for kij_multi_core_tb (same format as the Part 1 vectors).

The vectors of the trained model are in ../hardware/sim (exported with export_ece284_vectors.py from the
Part 1 model, the layer is unchanged). This script only adds random layers for extra RTL checks:

    python gen_random_vectors.py --seed 1 --out <dir>
    (cd ../hardware/sim && iverilog -P kij_multi_core_tb.NK=3 -o compiled -c filelist)
    (cd <dir> && vvp <path to compiled> +NO_VCD)
"""
import argparse

import numpy as np

from export_ece284_vectors import export_vectors


def main():
    p = argparse.ArgumentParser()
    p.add_argument('--seed', type=int, required=True)
    p.add_argument('--out', required=True)
    args = p.parse_args()

    rng = np.random.default_rng(args.seed)
    x_int = rng.integers(0, 16, size=(8, 4, 4))          # unsigned 4-bit activations
    w_int = rng.integers(-8, 8, size=(8, 8, 3, 3))       # signed 4-bit weights
    export_vectors(x_int, w_int, args.out)


if __name__ == '__main__':
    main()
