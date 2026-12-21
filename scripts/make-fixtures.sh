#!/usr/bin/env bash
# Generates the large benchmark files in Fixtures/generated from blocks.md.
# The output is deterministic, so benchmark runs compare like with like.
set -euo pipefail
cd "$(dirname "$0")/.."

source_file=Fixtures/markdown/blocks.md
out_dir=Fixtures/generated
ten_k_lines=10000
ten_mb=$((10 * 1024 * 1024))
mkdir -p "$out_dir"

# Repeats the source file until the output has at least the given bytes or lines.
repeat_source() {
    local limit_kind=$1 limit=$2 output=$3
    : > "$output"
    while true; do
        if [ "$limit_kind" = lines ] && [ "$(wc -l < "$output")" -ge "$limit" ]; then break; fi
        if [ "$limit_kind" = bytes ] && [ "$(wc -c < "$output")" -ge "$limit" ]; then break; fi
        cat "$source_file" "$source_file" "$source_file" "$source_file" >> "$output"
    done
}

repeat_source lines "$ten_k_lines" "$out_dir/large-10k-lines.tmp"
head -n "$ten_k_lines" "$out_dir/large-10k-lines.tmp" > "$out_dir/large-10k-lines.md"
rm "$out_dir/large-10k-lines.tmp"

repeat_source bytes "$ten_mb" "$out_dir/large-10mb.md"

wc -l -c "$out_dir"/*.md
