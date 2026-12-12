#!/usr/bin/env bash
# Runs multi_core_tb for 1, 2 and 4 cores and prints checks, errors, cycles and speedup.
# Run from this sim/ folder:  bash run_multicore.sh [vector_dir]
# vector_dir defaults to this folder (the vectors exported from the trained 16x16 model).
# The design files come from ../verilog through ./filelist, so the script also works on other vector folders.
set -e
SIM="$(cd "$(dirname "$0")" && pwd)"
VEC="$(cd "${1:-$SIM}" && pwd)"
BUILD="$(mktemp -d)"
trap 'rm -rf "$BUILD"' EXIT

printf '%-22s %-8s %-8s %-10s %s\n' config checks errors cycles speedup
base=""
for cfg in "1 1" "1 2" "2 1" "2 2"; do
  set -- $cfg
  (cd "$SIM" && iverilog -g2012 -P multi_core_tb.NI=$1 -P multi_core_tb.NO=$2 -s multi_core_tb \
                         -o "$BUILD/sim_$1$2" -c filelist)
  log="$(cd "$VEC" && vvp -n "$BUILD/sim_$1$2" +NO_VCD)"
  checks=$(echo "$log" | sed -n 's/.*checks=\([0-9]*\).*/\1/p')
  errors=$(echo "$log" | sed -n 's/.*errors=\([0-9]*\).*/\1/p')
  cycles=$(echo "$log" | sed -n 's/.*CYCLES total=\([0-9]*\).*/\1/p')
  if [ -z "$checks" ] || [ -z "$errors" ] || [ -z "$cycles" ]; then
    echo "NI=$1 NO=$2: simulation did not finish, log follows"; echo "$log"; exit 1
  fi
  [ -z "$base" ] && base=$cycles
  speed=$(awk -v b="$base" -v c="$cycles" 'BEGIN{printf "%.2fx", b/c}')
  printf '%-22s %-8s %-8s %-10s %s\n' "NI=$1 NO=$2 ($(( $1 * $2 )) core)" "$checks" "$errors" "$cycles" "$speed"
done
