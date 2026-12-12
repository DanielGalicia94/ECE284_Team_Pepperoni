"""Generate stimulus and golden files for multi_core_tb from features[27] of VGG16_quant_sq16 (16 in x 16 out).

--ckpt PATH uses the trained model, checks psum_recovered against the prehooked input of features[29] and exports one test image.
--random SEED makes random vectors for RTL bring-up.
The file format is the same as part4: activation_itile<t>.txt, weight_itile<t>_otile<u>_kij<k>.txt,
out_otile<u>.txt, out_pre_relu_otile<u>.txt, plus a readable vectors_info.txt.
"""
import argparse
import os
import sys
from pathlib import Path

import numpy as np

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))


def _pack(vals, bits, signed):
    lo, hi = (-(1 << (bits - 1)), (1 << (bits - 1)) - 1) if signed else (0, (1 << bits) - 1)
    vals = [int(v) for v in vals]
    if any(v < lo or v > hi for v in vals):
        raise ValueError(f'value out of {bits}-bit {"signed" if signed else "unsigned"} range: {vals}')
    return ''.join(format(v & ((1 << bits) - 1), f'0{bits}b') for v in reversed(vals))


def _write(path, header, lines):
    assert len(header) == 3 and not any(any(ch.isspace() for ch in h) for h in header)
    with open(path, 'w', encoding='ascii', newline='\n') as f:
        for h in header:
            f.write('#' + h + '\n')
        for ln in lines:
            f.write(ln + '\n')


def conv_int(x_int, w_int):
    """x_int [IC,H,W] int, w_int [OC,IC,3,3] int -> psum [OC,H,W] int64 (pad=1)."""
    ic, h, w = x_int.shape
    xp = np.zeros((ic, h + 2, w + 2), dtype=np.int64)
    xp[:, 1:-1, 1:-1] = x_int
    oc = w_int.shape[0]
    out = np.zeros((oc, h, w), dtype=np.int64)
    for ky in range(3):
        for kx in range(3):
            out += np.einsum('oi,ihw->ohw', w_int[:, :, ky, kx], xp[:, ky:ky + h, kx:kx + w])
    return out


def export(x_int, w_int, out_dir, note=''):
    x_int = np.asarray(x_int, dtype=np.int64)          # [IC,4,4]
    w_int = np.asarray(w_int, dtype=np.int64)          # [OC,IC,3,3]
    IC, H, W = x_int.shape
    OC = w_int.shape[0]
    assert (H, W) == (4, 4) and w_int.shape == (OC, IC, 3, 3)
    assert IC % 8 == 0 and OC % 8 == 0
    IT, OT = IC // 8, OC // 8
    assert x_int.min() >= 0 and x_int.max() <= 15
    assert w_int.min() >= -8 and w_int.max() <= 7

    psum = conv_int(x_int, w_int)                      # [OC,4,4]
    assert np.abs(psum).max() < 2 ** 15, 'psum does not fit signed 16 bit'
    relu = np.maximum(psum, 0)

    out_dir = Path(out_dir)
    out_dir.mkdir(parents=True, exist_ok=True)
    xpad = np.zeros((IC, 6, 6), dtype=np.int64)
    xpad[:, 1:5, 1:5] = x_int

    for t in range(IT):
        lines = [_pack(xpad[8 * t:8 * t + 8, n // 6, n % 6], 4, False) for n in range(36)]
        _write(out_dir / f'activation_itile{t}.txt',
               ['activation:row7..row0:unsigned4', f'itile{t}:in_ch{8 * t}..{8 * t + 7}:36_nij_6x6',
                'binary_words_follow'], lines)
        for u in range(OT):
            for k in range(9):
                ky, kx = divmod(k, 3)
                lines = [_pack(w_int[8 * u + oc, 8 * t:8 * t + 8, ky, kx], 4, True) for oc in range(8)]
                _write(out_dir / f'weight_itile{t}_otile{u}_kij{k}.txt',
                       ['weights:input_row7..row0:signed4', f'kernel_{ky}_{kx}:otile{u}:8_output_channels',
                        'oc0_first_oc7_last'], lines)
    for u in range(OT):
        for name, arr, tag in (('out', relu, 'expected_post_ReLU_integer'),
                               ('out_pre_relu', psum, 'expected_pre_ReLU_integer')):
            lines = [_pack(arr[8 * u:8 * u + 8, o // 4, o % 4], 16, True) for o in range(16)]
            _write(out_dir / f'{name}_otile{u}.txt',
                   ['output:col7..col0:signed16', f'otile{u}:16_locations:4x4_row_major', tag], lines)

    with open(out_dir / 'vectors_info.txt', 'w', encoding='utf-8', newline='\n') as f:
        f.write(f'{note}\n')
        f.write(f'IC={IC} OC={OC} -> IT={IT} input tiles x OT={OT} output tiles of 8x8\n')
        f.write(f'activation range {x_int.min()}..{x_int.max()}, weight range {w_int.min()}..{w_int.max()}\n')
        f.write(f'psum range {psum.min()}..{psum.max()} (signed16 OK)\n')
        f.write(f'zero activations: {np.mean(x_int == 0) * 100:.1f}%  zero weights: {np.mean(w_int == 0) * 100:.1f}%\n\n')
        f.write('pre-ReLU psum [oc][y][x]:\n')
        for oc in range(OC):
            f.write(f'oc{oc:2d}: ' + ' | '.join(' '.join(f'{v:6d}' for v in psum[oc, y]) for y in range(4)) + '\n')
    print(f'wrote {out_dir}  (IT={IT}, OT={OT}, psum range {psum.min()}..{psum.max()})')
    return psum


def from_checkpoint(ckpt, image_index=0, data_root=None):
    import torch
    import torch.nn.functional as F
    import torchvision
    import torchvision.transforms as transforms
    from models import VGG16_quant_sq16

    data_root = data_root or str(HERE / 'data')
    model = VGG16_quant_sq16()
    state = torch.load(ckpt, map_location='cpu', weights_only=False)
    model.load_state_dict(state['state_dict'])
    model = model.cuda().eval()

    normalize = transforms.Normalize(mean=[0.491, 0.482, 0.447], std=[0.247, 0.243, 0.262])
    test_set = torchvision.datasets.CIFAR10(root=data_root, train=False, download=False,
                                            transform=transforms.Compose([transforms.ToTensor(), normalize]))
    loader = torch.utils.data.DataLoader(test_set, batch_size=500, shuffle=False, num_workers=0)

    torch.backends.cudnn.allow_tf32 = False
    torch.backends.cuda.matmul.allow_tf32 = False
    correct = total = 0
    with torch.no_grad():
        for x, y in loader:
            correct += (model(x.cuda()).argmax(1).cpu() == y).sum().item()
            total += y.numel()
    acc = 100.0 * correct / total
    print(f'test accuracy: {correct}/{total} = {acc:.2f}%')

    conv, nxt = model.features[27], model.features[29]
    assert conv.in_channels == 16 and conv.out_channels == 16
    stored = {}
    h1 = conv.register_forward_pre_hook(lambda m, i: stored.__setitem__('x', i[0].detach().clone()))
    h2 = nxt.register_forward_pre_hook(lambda m, i: stored.__setitem__('nxt', i[0].detach().clone()))
    images, _ = next(iter(loader))
    with torch.no_grad():
        model(images[:max(8, image_index + 1)].cuda())
    h1.remove(); h2.remove()

    with torch.no_grad():
        x_q = conv.act_alq(stored['x'], conv.act_alpha)
        w_q = conv.weight_q.detach()
        dx = conv.act_alpha.detach().double() / (2 ** conv.bit - 1)
        dw = conv.weight_quant.wgt_alpha.detach().double() / (2 ** (conv.bit - 1) - 1)
        x_int = torch.round(x_q.double() / dx)
        w_int = torch.round(w_q.double() / dw)
        psum_int = F.conv2d(x_int, w_int, padding=1)
        rec = F.relu(psum_int * dx * dw)
        err = (rec - stored['nxt'].double()).abs()
    print(f'psum_recovered vs features[29] prehook: max err {err.max().item():.3e}, '
          f'mean err {err.mean().item():.3e}  (<1e-3: {err.max().item() < 1e-3})')
    note = (f'source: {ckpt}\nimage index {image_index} of CIFAR-10 test set\n'
            f'test accuracy {acc:.2f}%\npsum_recovered max err {err.max().item():.3e}, '
            f'mean err {err.mean().item():.3e}')
    return (x_int[image_index].cpu().numpy().astype(np.int64),
            w_int.cpu().numpy().astype(np.int64), note)


def main():
    p = argparse.ArgumentParser()
    g = p.add_mutually_exclusive_group(required=True)
    g.add_argument('--ckpt')
    g.add_argument('--random', type=int, metavar='SEED')
    p.add_argument('--out', required=True)
    p.add_argument('--image', type=int, default=0)
    p.add_argument('--ic', type=int, default=16)
    p.add_argument('--oc', type=int, default=16)
    args = p.parse_args()

    if args.ckpt:
        x_int, w_int, note = from_checkpoint(args.ckpt, args.image)
    else:
        rng = np.random.default_rng(args.random)
        x_int = rng.integers(0, 16, size=(args.ic, 4, 4))
        w_int = rng.integers(-7, 8, size=(args.oc, args.ic, 3, 3))
        note = f'random vectors, seed {args.random} (RTL bring-up only, not from the model)'
    export(x_int, w_int, args.out, note)


if __name__ == '__main__':
    main()
