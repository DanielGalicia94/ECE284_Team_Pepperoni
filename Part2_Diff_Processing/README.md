## Part2 Differential Input Processing notes

**Where ΔXi is computed:** in the **testbench** (emulating the host/DRAM).
The TB reads the raw 8-bit frames X0–X3, computes ΔXi = Xi − X0

**Pass / cycle counts (from simulation):** 
Passes: 5 
Cycles:4286 
