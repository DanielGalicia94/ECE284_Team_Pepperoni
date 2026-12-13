## Part 2 – Differential Input Processing: sim

All simulation files are in this folder. The testbench reads them by relative path.

| File | Content | Format |
|---|---|---|
| `filelist` | All design files plus `../verilog/core_tb.v`, as relative paths | one path per line |
| `X0.txt` – `X3.txt` | Provided input frames (updated version, unsigned 8-bit, 0–255) | 2048 decimal integers, shape [8,16,16] (C,H,W) |
| `weight.txt` | The weights W (8 output ch × 8 input ch, signed 4-bit) | 3 comment lines + 8 lines × 32 bits; line t = output channel t, input ch 7 at MSB |
| `golden_y0.txt` | Expected Y0 = W × X0 | 3 comment lines + 256 lines × 128 bits (8 × 16-bit signed psums, output ch 7 at MSB) |
| `golden_y1.txt` – `golden_y3.txt` | Expected reconstructed Yi = Y0 + W × ΔXi | same as above |

### Differences from the suggested names

- **`weight.txt` instead of `weight_kij0.txt` – `weight_kij8.txt`:** Part 2 computes Y = W × X as a 1×1 (pointwise) layer, so there is only one 8×8 weight tile (no 3×3 kernel, no kij loop). It is loaded into the PEs once and kept stationary for all 5 passes.
- **No `x0_high.txt`, `x0_low.txt`, `dx1.txt` – `dx3.txt`:** The testbench computes the stimulus itself from the raw frames, emulating the host/DRAM side:
  - X0_high = X0 >> 4 and X0_low = X0 & 15 (both unsigned 4-bit, `act_signed = 0`).
  - ΔXi = Xi − X0 (signed 4-bit, `act_signed = 1`). The testbench also checks that every ΔXi fits in [−8, 7].

  So the testbench reads `X0.txt` – `X3.txt` instead of separate stimulus files. The cost is one 8-bit subtraction per value on the host side; the RTL has no subtractor.
- **`golden_y0.txt` – `golden_y3.txt` instead of `y0.txt` – `y3.txt`:** same content (expected Y0 and reconstructed Y1–Y3).

### Python script

`gen_part2_diff.py` reads `X0.txt` – `X3.txt`, generates W (random signed 4-bit, seed 284), and writes `weight.txt` and `golden_y0.txt` – `golden_y3.txt`. It also prints the accuracy analysis for the report:
- for each frame, the max error, MSE and SQNR of the reconstructed Yi against W × Xi computed with the full 8-bit Xi;
- the fraction of ΔXi values that saturate at 4 bits.

Result: every ΔXi is in [−7, 7], so 0 / 6144 values saturate, max error = 0, MSE = 0, SQNR = ∞.

### Pass count

2 (X0) + 1 + 1 + 1 = 5 passes. The simulation prints the pass count and the array-phase cycles (4286 vs. an estimated 6856 for 8 passes).
