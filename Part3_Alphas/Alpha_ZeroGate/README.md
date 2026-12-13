### Zero Gating

## (initial, before presentation) 

**What it does:** When a PE's weight or activation is 0, its product is 0, so the MAC's work is wasted. Each PE detects this case and holds the multiplier and adder inputs at their previous values, so the MAC does not toggle. 

**Files touched:**

| File | Change |
|---|---|
| `mac_tile.v` | Added hold registers `a_mul` (4 b), `c_mul` (16 b), `zero_q` and `w_zero_q`; the MAC uses `a_mul`/`c_mul`; added the bypass `out_s = zero_q ? c_q : mac_out` |


| Parameter | Value | Change vs. Vanilla |
|---|---|---|
| Fmax | 115.26 MHz | -8.33 MHz (-6.7%) |
| Switching Activity | 20% | — |
| PVT | ss-1.2V-100C | — |
| Thermal Dynamic Power | 126.23 mW | +26.93 mW (+27.1%) |
| Total Logic Elements | 6,798 | +1,974 (+40.9%) |
| Total Registers | 3,592 | +1,240 (+52.7%) |
| Total Operations | 8x8x2 = 128 | — |
| GOPs/s | 14.75 | -1.07 (-6.7%) |
| TOPs/W | 0.117 | -0.042 (-26.6%) |

## How to run

It should be ready for the 

iveri filelist

irun

but if for some reason that doesn't work try 

```
cd hardware/sim
\irun -f filelist
```