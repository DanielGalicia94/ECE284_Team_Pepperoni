"""Compression analysis for the OS activation and weight streams (Ch.9 pp. 22-24, Ch.10 p.3).

Usage (from this software/ folder):
    python3 compression_analysis.py ../hardware/sim ../hardware/sim/extra_data/pruned_4x4

For each data folder it reads activation.txt and weight_kij0..8.txt, builds the exact
word streams the OS SRAMs hold (activation: 2 passes x 72 words, weight: 72 words, 8 lanes of
4 bits each) and compares the storage size of four formats:

  raw          4 bits per value (what the base OS SRAM stores)
  guard-word   1 guard bit per 32-bit word + 32 bits per non-zero word
               (built in hardware in netlists/zero_gated_sram.v)
  huffman-2    2-symbol Huffman from Ch.9 p.24: zero = 1 bit, non-zero = 1 + 4 bits
  rlc          Eyeriss-style run-length code from Ch.9 p.22, scaled to 4-bit data:
               (zero-run 5 bits, value 4 bits) pairs, 7 pairs per 64-bit word
               (63 bits + 1 "last word" bit); a run longer than 31 uses a filler pair
"""
import sys
import numpy as np


def lines(path):
    return [l.strip() for l in open(path) if l.strip() and not l.startswith('#')]


def load(folder):
    x = np.zeros((8, 36), int)                       # [ic, nij] on the padded 6x6 input
    for nij, l in enumerate(lines(f'{folder}/activation.txt')):
        for ic in range(8):
            x[ic, nij] = int(l[32 - 4 * (ic + 1):32 - 4 * ic], 2)
    w = np.zeros((8, 8, 9), int)                     # [oc, ic, kij]
    for k in range(9):
        for oc, l in enumerate(lines(f'{folder}/weight_kij{k}.txt')):
            for ic in range(8):
                v = int(l[32 - 4 * (ic + 1):32 - 4 * ic], 2)
                w[oc, ic, k] = v - 16 if v > 7 else v
    return x, w


def os_streams(x, w):
    act = []                                         # 144 words x 8 lanes (rows = output pixels)
    for p in range(2):
        for k in range(9):
            for ic in range(8):
                act.append([x[ic, (o // 4 + k // 3) * 6 + (o % 4 + k % 3)] for o in range(p * 8, p * 8 + 8)])
    wgt = [[w[oc, ic, k] for oc in range(8)] for k in range(9) for ic in range(8)]   # 72 words x 8 lanes
    return np.array(act), np.array(wgt)


def raw_bits(words):
    return words.size * 4


def guard_bits(words):
    nz_words = int((words != 0).any(axis=1).sum())
    return len(words) + 32 * nz_words


def huffman2_bits(words):
    v = words.flatten()
    return int((v == 0).sum()) * 1 + int((v != 0).sum()) * 5


def rlc_bits(words):
    v = words.flatten()
    pairs, run = 0, 0
    for val in v:
        if val == 0:
            run += 1
            if run == 32:                            # run field full: emit a filler pair
                pairs += 1
                run = 0
        else:
            pairs += 1
            run = 0
    if run:
        pairs += 1                                   # trailing zeros
    words64 = -(-pairs // 7)
    return words64 * 64


def report(folder):
    x, w = load(folder)
    act, wgt = os_streams(x, w)
    print(f'\n=== {folder} ===')
    print(f'activation values that are zero: {(act == 0).mean() * 100:.0f}%   '
          f'all-zero activation words: {int((act == 0).all(axis=1).sum())} of {len(act)}')
    print(f'weight values that are zero:     {(wgt == 0).mean() * 100:.0f}%   '
          f'all-zero weight words:     {int((wgt == 0).all(axis=1).sum())} of {len(wgt)}')
    print(f'{"format":<12}{"activation bits":>17}{"vs raw":>9}{"weight bits":>14}{"vs raw":>9}')
    for name, fn in [('raw', raw_bits), ('guard-word', guard_bits), ('huffman-2', huffman2_bits), ('rlc', rlc_bits)]:
        a, b = fn(act), fn(wgt)
        print(f'{name:<12}{a:>17}{a / raw_bits(act) * 100:>8.0f}%{b:>14}{b / raw_bits(wgt) * 100:>8.0f}%')


if __name__ == '__main__':
    for folder in (sys.argv[1:] or ['../hardware/sim', '../hardware/sim/extra_data/pruned_4x4']):
        report(folder)
