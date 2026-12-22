#!/usr/bin/env bash
# Pretends to back up a folder: it only prints what it would do.
set -euo pipefail

source_name="photos"
target_name="photos-copy"
keep_days=30
count=0

describe() {
    local step=$1
    echo "Step $step: $2"
}

describe 1 "look at '$source_name'"
describe 2 "copy it to '$target_name'"

for album in spring summer autumn; do
    count=$((count + 1))
    echo "  would copy $source_name/$album"
done

if [ "$count" -gt 2 ]; then
    echo "$count albums, kept for $keep_days days"
else
    echo "Nothing much to do"
fi

echo "Done. No file was changed."
