#!/bin/bash

set -e

ROOT_DIR="$(pwd)"

echo "Test sobel direction"
for dir in "$ROOT_DIR"/results/*/; do
    if [[ ! -f "${dir}output_gaussian.hex" ]]; then
        continue
    fi

    folder_name=$(basename "$dir")
    echo "Testing $folder_name"
    (
        cd "$dir"
    )

    if [[ -f "${dir}4_direction.hex" ]]; then
        actual_hash=$(sha256sum "${dir}output_dir.hex" | awk '{print $1}')
        expected_hash=$(sha256sum "${dir}4_direction.hex" | awk '{print $1}')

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