#!/bin/bash

set -e

ROOT_DIR="$(pwd)"
echo "Compiling verilog"
iverilog -o sim_sobel_nms.vvp sobel.v nms.v sobel_nms.v tb_sobel_nms.v

echo "Running sobel + nms simulation"
for dir in "$ROOT_DIR"/results/*/; do
    if [[ ! -f "${dir}output_gaussian.hex" ]]; then
        continue
    fi

    folder_name=$(basename "$dir")
    echo "Testing $folder_name"
    rm -f "${dir}output_nms.hex"
    (
        cd "$dir"
        vvp "$ROOT_DIR/sim_sobel_nms.vvp" > /dev/null
    )

    if [[ -f "${dir}5_nms.hex" ]]; then
        actual_hash=$(sha256sum "${dir}output_nms.hex" | awk '{print $1}')
        expected_hash=$(sha256sum "${dir}5_nms.hex" | awk '{print $1}')

        if [[ "$actual_hash" == "$expected_hash" ]]; then
            echo ":     Bit accuracy ok | Hash: $actual_hash"
        else
            echo ":     Fail    | Got:      $actual_hash"
            echo ":             | Expected: $expected_hash"
        fi
    else
        echo "Done (No expected 5_nms.hex to compare)"
    fi
done