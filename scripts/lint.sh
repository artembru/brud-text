#!/usr/bin/env bash
# Fails on any SwiftLint or SwiftFormat finding.
set -euo pipefail
cd "$(dirname "$0")/.."
swiftlint lint --strict --quiet
swiftformat --lint .
