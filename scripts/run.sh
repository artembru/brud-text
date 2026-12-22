#!/usr/bin/env bash
# Builds and opens the app.
set -euo pipefail
cd "$(dirname "$0")/.."
scripts/bootstrap.sh
open "build/dev.noindex/Build/Products/Debug/Brud Text Dev.app"
