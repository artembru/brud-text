#!/usr/bin/env bash
# Measures the editor against the performance budgets; fails if one is exceeded.
set -euo pipefail
cd "$(dirname "$0")/.."
[ -f Fixtures/generated/large-10mb.md ] && [ -f Fixtures/generated/large-10k-lines.tex ] || scripts/make-fixtures.sh
swift run --package-path Packages/EditorKit -c release EditorBenchmarks "$PWD/Fixtures/generated"
