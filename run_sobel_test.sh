#!/bin/bash

set -e

ROOT_DIR="$(pwd)"
echo "Compiling verilog"
iverilog -o sim_sobel.vvp sobel.v tb_sobel.v

echo "Running sobel simulation"
for dir in "$ROOT_DIR"/results/*/; do
    if [[ ! -f "${dir}output_gaussian.hex" ]]; then
        continue
    fi

    folder_name=$(basename "$dir")
    echo "Testing $folder_name"
    (
        cd "$dir"
        vvp "$ROOT_DIR/sim_sobel.vvp" > /dev/null
    )

    if [[ -f "${dir}3_edges.hex" ]]; then
        actual_hash=$(sha256sum "${dir}output_sobel.hex" | awk '{print $1}')
        expected_hash=$(sha256sum "${dir}3_edges.hex" | awk '{print $1'})

        if [[ "$actual_hash" == "$expected_hash" ]]; then
            echo ":     Bit accuracy ok | Hash: $actual_hash"
        else
            echo ":     Fail    | Hash: $actual_hash" 
            echo ":             | Hash: $expected_hash"
        fi
    else 
        echo "Done (No expected 3_edges.hex to compare)"
    fi
done