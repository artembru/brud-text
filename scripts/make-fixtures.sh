#!/usr/bin/env bash
# Generates the large benchmark files in Fixtures/generated from the samples.
# The output is deterministic, so benchmark runs compare like with like.
set -euo pipefail
cd "$(dirname "$0")/.."

markdown=Fixtures/markdown/blocks.md
latex=Fixtures/latex/article.tex
out_dir=Fixtures/generated
ten_k_lines=10000
ten_mb=$((10 * 1024 * 1024))
mkdir -p "$out_dir"

# Repeats the source file until the output has at least the given bytes or lines.
repeat_source() {
    local source_file=$1 limit_kind=$2 limit=$3 output=$4
    : > "$output"
    while true; do
        if [ "$limit_kind" = lines ] && [ "$(wc -l < "$output")" -ge "$limit" ]; then break; fi
        if [ "$limit_kind" = bytes ] && [ "$(wc -c < "$output")" -ge "$limit" ]; then break; fi
        cat "$source_file" "$source_file" "$source_file" "$source_file" >> "$output"
    done
}

# Repeats a sample to exactly 10,000 lines.
ten_k_line_file() {
    repeat_source "$1" lines "$ten_k_lines" "$2.tmp"
    head -n "$ten_k_lines" "$2.tmp" > "$2"
    rm "$2.tmp"
}

ten_k_line_file "$markdown" "$out_dir/large-10k-lines.md"
ten_k_line_file "$latex" "$out_dir/large-10k-lines.tex"

repeat_source "$markdown" bytes "$ten_mb" "$out_dir/large-10mb.md"

wc -l -c "$out_dir"/*.md "$out_dir"/*.tex
