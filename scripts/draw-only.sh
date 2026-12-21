#!/usr/bin/env bash
# Fails when an app on packages/ui builds a tree node without its Draw: a call to
# `Tree.element` or `Tree.hearing`, or an `Element(…)` or `Text(…)` built (not matched). Draw's
# builders are the one place a tag and an attribute name are spelled, but Roc has no
# package-private, so `Tree.element`, `Tree.hearing` and `Tree.Node`'s variants stay public for
# Draw; this check keeps the app to Draw.
#   scripts/draw-only.sh [directory]   (default platform/examples/gallery, the example on ui)
# Each line is read with its string and character literals blanked (so a `#` or `=>` in one is
# neither a comment nor a match arrow), then its comment dropped. What stands before the line's
# last `=>` is a pattern (a match, not a build); after it, or on a line with none, is code.
# Refused anywhere: `Tree.element` or `Tree.hearing`, called or not (`mk = Tree.element`), and an
# import of `tree.Tree` other than exactly `import tree.Tree` (an alias would hide
# `Tree.element`). Refused in code: `Element(` or `Text(` (a build), and `Tree.Node.Element` or
# `Tree.Node.Text`, called or not.
# Only the directory's own *.roc files are read, not subdirectories.
# Allowed, by name only, for a test fixture that must build what no builder writes:
#   LayoutFixture.roc
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
dir="${1:-$root/platform/examples/gallery}"
status=0
for file in "$dir"/*.roc; do
    case "$(basename "$file")" in
        LayoutFixture.roc) continue ;;
    esac
    awk -v file="$file" '
        function refuse(why) {
            print file ":" NR ": " why ": " $0
            bad = 1
        }
        {
            line = $0
            gsub(/"([^"\\]|\\.)*"/, "\"\"", line)
            gsub(/\047([^\047\\]|\\.)*\047/, "\047\047", line)
            sub(/#.*/, "", line)
            if (line ~ /^[ \t]*import[ \t]+tree\.Tree/ && line !~ /^[ \t]*import[ \t]+tree\.Tree[ \t]*$/) {
                refuse("imports tree.Tree other than as itself")
            }
            if (line ~ /(^|[^A-Za-z0-9_.])Tree\.(element|hearing)([^A-Za-z0-9_]|$)/) {
                refuse("uses Tree.element or Tree.hearing")
            }
            n = split(line, parts, "=>")
            code = parts[n]
            if (code ~ /(^|[^A-Za-z0-9_.])Tree\.Node\.(Element|Text)([^A-Za-z0-9_]|$)/ || code ~ /(^|[^A-Za-z0-9_.])(Element|Text)\(/) {
                refuse("builds a node without Draw")
            }
        }
        END { exit bad }
    ' "$file" || status=1
done
if [ "$status" -ne 0 ]; then
    echo "draw-only: build these with packages/ui's Draw (or see the allowed list in scripts/draw-only.sh)" >&2
fi
exit "$status"
