#!/bin/bash
set -e 

ROOT_DIR="$(pwd)"

echo "Compiling Verilog"
iverilog -o rgb_sim.vvp rgb_to_gray.v tb_rgb_to_gray.v

echo "Running simulation"
for dir in "$ROOT_DIR"/results/*/; do
    if [[ ! -f "${dir}input_rgb.hex" ]]; then
        continue
    fi

    folder_name=$(basename "$dir")
    echo -n "Testing $folder_name"
    (
        cd "$dir"
        vvp "$ROOT_DIR/rgb_sim.vvp" > /dev/null 
    )
    if [[ -f "${dir}1_gray.hex" ]]; then
        actual_hash=$(sha256sum "${dir}output_gray.hex" | awk '{print $1}')
        expected_hash=$(sha256sum "${dir}1_gray.hex" | awk '{print $1}')

        if [[ "$actual_hash" == "$expected_hash" ]]; then
            echo ":     Bit accuracy ok | Hash: $actual_hash"
        else
            echo ":     Fail    | Hash: $actual_hash" 
            echo ":             | Hash: $expected_hash"
        fi
    else
        echo "DONE (No expected_gray.hex to compare)"
    fi
done