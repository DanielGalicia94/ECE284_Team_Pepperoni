import argparse
from pathlib import Path
import sys
import numpy as np
import torch


def load_weights(software, kernel):
    sys.path.insert(0, str(software.resolve()))
    from models.vgg_quant import VGG16_quant

    model = VGG16_quant()
    checkpoint = torch.load(
        software / 'final_model/final_model_checkpoints/model_best.pth.tar',
        map_location='cpu', weights_only=False)
    model.load_state_dict(checkpoint['state_dict'])
    model.eval()
    layer = model.features[27]
    if tuple(layer.weight.shape) != (8, 8, 3, 3) or layer.bit != 4:
        raise ValueError('Expected the vanilla 8x8, 3x3, 4-bit squeezed layer')
    with torch.no_grad():
        weight_q = layer.weight_quant(layer.weight)
        delta_w = layer.weight_quant.wgt_alpha.item() / 7
        w_int = (weight_q / delta_w).round().to(torch.int64).numpy()
    if not np.all((-7 <= w_int) & (w_int <= 7)):
        raise ValueError('Weights outside the trained signed 4-bit range')
    kh, kw = divmod(kernel, 3)
    return w_int[:, :, kh, kw]  # [output channel, input channel]


def read_frame(path, fmt, lane0_lsb):
    tokens = []
    for line in path.read_text().splitlines():
        tokens.extend(line.split('#', 1)[0].split('//', 1)[0].split())
    if fmt.startswith('packed-'):
        base = 2 if fmt == 'packed-bin' else 16
        values = []
        for token in tokens:
            word = int(token, base)
            if not 0 <= word < 2**64:
                raise ValueError(f'{path}: invalid packed 64-bit activation word')
            lanes = [(word >> (8*i)) & 255 for i in range(8)]
            values.append(lanes if lane0_lsb else lanes[::-1])
        x = np.asarray(values, dtype=np.int64)
    else:
        base = {'decimal': 10, 'binary': 2, 'hex': 16}[fmt]
        x = np.asarray([int(t, base) for t in tokens], dtype=np.int64).reshape(8, -1).T
    if not x.size or x.ndim != 2 or x.shape[1] != 8 or not np.all((0 <= x) & (x <= 255)):
        raise ValueError(f'{path}: expected unsigned 8-bit activations, 8 per vector')
    return x  # [position, input channel]


def write_vectors(path, values, fmt, bits, lane0_lsb):
    values = np.asarray(values, dtype=np.int64)
    if not np.all((values >= -(1 << (bits-1))) & (values < (1 << (bits-1)))):
        raise ValueError(f'{path}: values do not fit signed {bits} bits')
    if fmt == 'decimal':
        lines = [' '.join(map(str, row)) for row in values]
    elif fmt == 'decimal-scalar':
        lines = [str(v) for v in values.flat]
    else:
        lines = []
        for row in values:
            lanes = row[::-1] if lane0_lsb else row
            word = ''.join(format(int(v) & ((1 << bits)-1), f'0{bits}b') for v in lanes)
            lines.append(word if fmt == 'packed-bin' else format(int(word, 2), f'0{(len(word)+3)//4}x'))
    if fmt == 'packed-bin':
        if bits == 4 and path.name == 'weight.txt':
            header = ['#col0row7[msb-lsb],col0row6[msb-lst],....,col0row0[lsb]', '#col1row7[msb-lsb],col1row6[msb-lst],....,col1row0[lsb]', '#................']
        else:
            header = ['#time0col7[msb-lsb],time0col6[msb-lst],....,time0col0[lsb]', '#time1col7[msb-lsb],time1col6[msb-lst],....,time1col0[lsb]', '#................']
        lines = header + lines
    path.write_text('\n'.join(lines) + '\n', encoding='ascii')


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('--software', type=Path, default=Path('Part1_Vanilla/software'))
    p.add_argument('--sim-dir', type=Path, required=True)
    p.add_argument('--kernel', type=int, choices=range(9), default=4)
    p.add_argument('--input-format', choices=['decimal','binary','hex','packed-bin','packed-hex'], default='decimal')
    p.add_argument('--output-format', choices=['decimal','decimal-scalar','packed-bin','packed-hex'], default='packed-bin')
    p.add_argument('--weight-format', choices=['decimal','decimal-scalar','packed-bin','packed-hex'])
    p.add_argument('--psum-bits', type=int, default=16)
    p.add_argument('--lane0-msb', action='store_true')
    p.add_argument('--delta-min', type=int, choices=[-8,-7], default=-8)
    args = p.parse_args()
    lane0_lsb = not args.lane0_msb
    W = load_weights(args.software, args.kernel)
    X = [read_frame(args.sim_dir / f'X{i}.txt', args.input_format, lane0_lsb) for i in range(4)]
    if any(x.shape != X[0].shape for x in X):
        raise ValueError('All four frames must have identical shapes')

    # Each input vector is a row; W is [output, input].
    Y_ref = [x @ W.T for x in X]
    Y0 = 16 * ((X[0] >> 4) @ W.T) + ((X[0] & 15) @ W.T)
    Y = [Y0]
    saturated = total = 0
    for i in range(1, 4):
        delta = X[i] - X[0]
        clipped = np.clip(delta, args.delta_min, 7)
        saturated += np.count_nonzero(delta != clipped)
        total += delta.size
        Y.append(Y0 + clipped @ W.T)
        print(f'Frame {i}: saturated {np.count_nonzero(delta != clipped)}/{delta.size}')

    write_vectors(args.sim_dir / 'weight.txt', W, args.weight_format or args.output_format, 4, lane0_lsb)
    for i, (y, ref) in enumerate(zip(Y, Y_ref)):
        write_vectors(args.sim_dir / f'golden_y{i}.txt', y, args.output_format, args.psum_bits, lane0_lsb)
        error = (y-ref).astype(np.float64)
        mse = np.mean(error**2)
        signal = np.mean(ref.astype(np.float64)**2)
        sqnr = np.inf if mse == 0 and signal > 0 else (10*np.log10(signal/mse) if mse > 0 and signal > 0 else (-np.inf if mse > 0 else np.nan))
        print(f'Frame {i}: max error={np.max(np.abs(error)):g}, MSE={mse:g}, SQNR={sqnr:g} dB')
    print(f'Total saturation: {saturated}/{total} ({100*saturated/total:.4f}%)')
    print(f'Exported trained layer 27 kernel position {args.kernel}; {X[0].shape[0]} vectors/frame')


if __name__ == '__main__':
    main()