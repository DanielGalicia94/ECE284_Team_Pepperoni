# Alphas by Phani Sushrutha Garimella

Add these rows to the table in `Part3_Alphas/README.md` (renumber if teammates already use these folder names; all paths inside are relative).

| Folder | Alpha | Type |
|---|---|---|
| `alpha1` | Output-stationary (OS) dataflow for features[27] | hardware |
| `alpha2` | OS + zero-skip PE (guard bits, operand isolation) | hardware |
| `alpha3` | OS + structured pruning with input-channel skipping | hardware + software |
| `alpha4` | OS + double buffering (two activation banks, shadow psum register) | hardware |
| `alpha5` | OS + zero-word compression with guard bits | hardware + software |

alpha2 to alpha5 were added after the poster session.
Each hardware folder runs on its own: `cd alphaN/hardware/sim`, `iveri filelist`, `irun`.
