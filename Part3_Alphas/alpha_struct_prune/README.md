# Struct Pruning Alpha
## (initial, before presentation) 
This alpha was completed to this point before the presentation, more recent commits reflect updating  the directory structure to make grading easier.  

# FPGA Mapping of Structured Pruning 

| Parameter | Value | Change vs. Vanilla |
|---|---|---|
| Fmax | 107.38 MHz | -16.21 MHz (-13.1%) |
| Switching Activity | 20% | — |
| PVT | ss-1.2V-100C | — |
| Thermal Dynamic Power | 114.85 mW | +15.55 mW (+15.7%) |
| Total Logic Elements | 6,812 | +1,988 (+41.2%) |
| Total Registers | 2,416 | +64 (+2.7%) |
| Total Operations | 8x8x2 = 128 | — |
| GOPs/s | 13.74 | -2.08 (-13.1%) |
| TOPs/W | 0.120 | -0.040 (-24.9%) |

**How to run:**  

From hardware/ directory, using bash or WSL, run:<br>
`bash sim/run_reduced_tests.sh`  
`bash masking/sim/run_mask_tests.sh`
`python3 sim/check_compact_mapping.py`  

