#!/bin/bash
# Build and run the random test at depths 2, 4 and 16.
# Usage:  ./run_tests.sh            (tests rtl/fifo.sv)
#         FIFO_RTL=other.sv ./run_tests.sh
set -e
cd "$(dirname "$0")"
RTL="${FIFO_RTL:-rtl/fifo.sv}"
BUILD="$(mktemp -d)"            # Verilator cannot build in a folder with spaces
trap 'rm -rf "$BUILD"' EXIT

for DEPTH in 2 4 16; do
    verilator --binary --timing --timescale 1ns/1ps --top-module tb_fifo -GDEPTH=$DEPTH \
        -Mdir "$BUILD/depth_$DEPTH" "$RTL" tb/tb_fifo.sv > "$BUILD/build_$DEPTH.log" 2>&1 \
        || { cat "$BUILD/build_$DEPTH.log"; exit 1; }
    "$BUILD/depth_$DEPTH/Vtb_fifo"
done
echo "All depths passed"
