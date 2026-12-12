#!/usr/bin/env bash
# Runs kij_multi_core_tb for 1, 3 and 9 cores and prints checks, errors, cycles and speedup over Vanilla.
# Run from this sim/ folder:  bash run_kij.sh [vector_dir]
# vector_dir defaults to this folder (the vectors of the trained Part 1 model).
set -e
SIM="$(cd "$(dirname "$0")" && pwd)"
VEC="$(cd "${1:-$SIM}" && pwd)"
BUILD="$(mktemp -d)"
trap 'rm -rf "$BUILD"' EXIT

# Vanilla baseline: 1906 cycles.
base=1906

printf '%-10s %-8s %-8s %-10s %s\n' design checks errors cycles speedup
printf '%-10s %-8s %-8s %-10s %s\n' Vanilla - - "$base" 1.00x

for nk in 1 3 9; do
  (cd "$SIM" && iverilog -P kij_multi_core_tb.NK=$nk -o "$BUILD/sim_$nk" -c filelist)
  log="$(cd "$VEC" && vvp -n "$BUILD/sim_$nk" +NO_VCD)"
  checks=$(echo "$log" | sed -n 's/.*checks=\([0-9]*\).*/\1/p')
  errors=$(echo "$log" | sed -n 's/.*errors=\([0-9]*\).*/\1/p')
  cycles=$(echo "$log" | sed -n 's/.*CYCLES total=\([0-9]*\).*/\1/p')
  if [ -z "$checks" ] || [ -z "$errors" ] || [ -z "$cycles" ]; then
    echo "NK=$nk: simulation did not finish, log follows"; echo "$log"; exit 1
  fi
  speed=$(awk -v b="$base" -v c="$cycles" 'BEGIN{printf "%.2fx", b/c}')
  printf '%-10s %-8s %-8s %-10s %s\n' "NK=$nk" "$checks" "$errors" "$cycles" "$speed"
done
