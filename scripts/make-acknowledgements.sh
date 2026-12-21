#!/usr/bin/env bash
# Writes App/Resources/Acknowledgements.txt from the license files of the
# resolved packages, for the Acknowledgements window. Run after a dependency
# changes (and list it in docs/THIRD_PARTY_LICENSES.md).
set -euo pipefail
cd "$(dirname "$0")/.."
(cd Packages/EditorKit && swift package resolve >/dev/null)
checkouts=Packages/EditorKit/.build/checkouts
out=App/Resources/Acknowledgements.txt
{
    echo "Brud Text uses the following open-source software. Thank you to its authors."
    for package in $(swift package --package-path Packages/EditorKit show-dependencies --format flatlist 2>/dev/null | sort -u); do
        [ -d "$checkouts/$package" ] || continue  # the project's own packages
        license=$(ls "$checkouts/$package" | grep -iE '^(license|copying)' | head -1 || true)
        [ -n "$license" ] || continue
        echo
        echo "────────────────────────────────────────"
        echo "$package"
        echo
        cat "$checkouts/$package/$license"
    done
} > "$out"
echo "wrote $out"
