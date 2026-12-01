#!/bin/bash

set -e

ROOT_DIR="$(pwd)"
echo "Compiling verilog"
iverilog -o sim_gaussian.vvp gaussian.v tb_gaussian.v

echo "Running gaussian simulation"
for dir in "$ROOT_DIR"/results/*/; do
    if [[ ! -f "${dir}output_gray.hex" ]]; then
        continue
    fi

    folder_name=$(basename "$dir")
    echo -n "Testing $folder_name"
    (
        cd "$dir"
        vvp "$ROOT_DIR/sim_gaussian.vvp" > /dev/null
    )

    if [[ -f "${dir}2_blurred.hex" ]]; then
        actual_hash=$(sha256sum "${dir}output_gaussian.hex" | awk '{print $1}')
        expected_hash=$(sha256sum "${dir}2_blurred.hex" | awk '{print $1}')

        if [[ "$actual_hash" == "$expected_hash" ]]; then
            echo ":     Bit accuracy ok | Hash: $actual_hash"
        else
            echo ":     Fail    | Hash: $actual_hash" 
            echo ":             | Hash: $expected_hash"
        fi
    else 
        echo "Done (No expected 2_blurred.hex to compare)"
    fi
done