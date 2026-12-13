### Clock Gating


**What it does:** Each block receives clock edges only on cycles when it has work. A latch-based clock gate captures an enable signal while the clock is low (glitch-free) and passes the clock only when the enable is 1. The enables come from existing control signals, so the savings do not depend on the data.

**Files touched:**

| File | Change |
|---|---|
| `clk_gate.v` | **New:** latch-based clock gate (`gclk = clk & en_latch`) |
| `mac_tile.v` | `a_q`, `b_q`, `c_q` moved to a gated clock enabled by `inst_w != 00`; `inst_q` and `load_ready_q` stay on `clk` |
| `l0.v` | Each row FIFO gets a write clock gated by `wr` and a read clock gated by `rd_en[i]` |
| `ofifo.v` | Each column FIFO gets a write clock gated by `wr[i]` and a read clock gated by `rd` |
| `sfp.v` | Accumulator moved to a clock gated by `acc \| relu` |
| `filelist` | Added `clk_gate.v` |

| Parameter | Value | Change vs. Vanilla |
|---|---|---|
| Fmax | 124.46 MHz | +0.87 MHz (+0.7%) |
| Switching Activity | 20% | — |
| PVT | ss-1.2V-100C | — |
| Thermal Dynamic Power | 65.27 mW | -34.03 mW (-34.3%) |
| Total Logic Elements | 4,711 | -113 (-2.3%) |
| Total Registers | 1,984 | -368 (-15.6%) |
| Total Operations | 8x8x2 = 128 | — |
| GOPs/s | 15.93 | +0.11 (+0.7%) |
| TOPs/W | 0.244 | +0.085 (+53.2%) |


## How to run

It should be ready for the 

iveri filelist

irun

but if for some reason that doesn't work try 

```
cd hardware/sim
\irun -f filelist
```