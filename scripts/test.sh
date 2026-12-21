#!/usr/bin/env bash
# Runs the unit tests of every package.
set -euo pipefail
cd "$(dirname "$0")/.."
for package in Packages/*/; do
    echo "Testing $package"
    swift test --package-path "$package"
done
