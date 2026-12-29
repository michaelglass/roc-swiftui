#!/usr/bin/env bash
# Fails when an app's Roc calls one of packages/ui's `Ui` helpers made public only for the
# generated Elements.roc. Roc has no package-private, so these are members of `Ui` that any
# module may name; this check keeps them out of apps, as scripts/draw-only.sh keeps `View` out.
#   scripts/ui-helpers.sh [directory …]   (default: platform/examples)
# Every .roc file under each directory is read. Each line is read with its string and character
# literals blanked, then its comment dropped (as draw-only.sh reads them), and refused when it
# names `Ui.<helper>`, called or not, for a helper below, or imports `ui.Ui` other than exactly
# `import ui.Ui` (an alias would hide `Ui.<helper>`, as draw-only.sh refuses one of `view.View`).
# The helpers:
helpers=(
    insets_word
    distribution_word
    frame_attrs
    sent
    bool_word
    bool_of_word
    test_attrs
    bezel_attrs_all
    placeholder_attrs
    horizontal_align_word
    color_word
)
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
if [ "$#" -eq 0 ]; then
    set -- "$root/platform/examples"
fi
names=$(IFS='|'; echo "${helpers[*]}")
status=0
while IFS= read -r file; do
    awk -v file="$file" -v names="$names" '
        {
            line = $0
            gsub(/"([^"\\]|\\.)*"/, "\"\"", line)
            gsub(/\047([^\047\\]|\\.)*\047/, "\047\047", line)
            sub(/#.*/, "", line)
            if (line ~ /^[ \t]*import[ \t]+ui\.Ui([^A-Za-z0-9_]|$)/ && line !~ /^[ \t]*import[ \t]+ui\.Ui[ \t]*$/) {
                print file ":" NR ": imports ui.Ui other than as itself: " $0
                bad = 1
            }
            if (line ~ ("(^|[^A-Za-z0-9_.])Ui\\.(" names ")([^A-Za-z0-9_]|$)")) {
                print file ":" NR ": calls a Ui helper public only for Elements.roc: " $0
                bad = 1
            }
        }
        END { exit bad }
    ' "$file" || status=1
done < <(find "$@" -name '*.roc' -not -path '*/build/*' | sort)
if [ "$status" -ne 0 ]; then
    echo "ui-helpers: these helpers are packages/ui's own; build with Draw (see scripts/ui-helpers.sh)" >&2
fi
exit "$status"
