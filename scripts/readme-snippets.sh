#!/usr/bin/env bash
# Checks that every code block in the READMEs is a copy of a region of an example's source.
#   scripts/readme-snippets.sh [README …]   (default: README.md and every README.md under
#   packages/, platform/ and glue/)
# A README marks each fenced block with the region it copies, on the line before the fence:
#   <!-- snippet: platform/examples/counter/main.roc#program -->
# The path is from the repository's root (ROOT, default this script's repository). The source
# marks the region with comment lines, `readme: <name>` before it and `readme: end` after it,
# in its own comment syntax (`# readme: program`, `// readme: host`). The block must equal the
# region's lines, less their common indentation and the blank lines at either end, with any other
# region's marker lines left out.
# Every fenced block is checked, whatever its label (`text` too), fenced by backticks or tildes,
# at any indent (a fence under a list item: its body is read less the fence's indent), and in a
# blockquote. A code block the check cannot tie to a region fails: an indented code block (4
# spaces or a tab after a blank line, a heading or a closing fence; a nested list item is not one)
# and a <pre> block. The marker may name any file: that it is an example app's, and
# not a test's, is the author's to keep. Exits 1 naming each block that differs, has no marker,
# or names a region that is missing, unended or marked twice.
set -euo pipefail
root="${ROOT:-$(cd "$(dirname "$0")/.." && pwd)}"
if [ "$#" -eq 0 ]; then
    readmes=(README.md)
    for dir in packages platform glue; do
        [ -d "$root/$dir" ] || continue
        while IFS= read -r found; do readmes+=("${found#"$root"/}"); done \
            < <(find "$root/$dir" -name README.md -not -path '*/build/*' | sort)
    done
    set -- "${readmes[@]}"
fi
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
failed=0

# `region file name`: the region's lines, dedented, on stdout; exits 2 when missing, 3 when
# unended, 4 when marked twice.
region() {
    awk -v name="$2" '
        function marker(line,   m) {
            if (match(line, /^[ \t]*(#+|\/\/)[ \t]*readme:[ \t]*/)) {
                m = substr(line, RLENGTH + 1)
                sub(/[ \t]+$/, "", m)
                return m
            }
            return ""
        }
        {
            m = marker($0)
            if (m == "") { if (inside) lines[++n] = $0; next }
            if (inside && m == "end") {
                if (depth > 0) depth--
                else { inside = 0; ended = 1 }
                next
            }
            if (inside) { depth++; next }
            if (m == name) { starts++; inside = 1; depth = 0 }
        }
        END {
            if (starts == 0) exit 2
            if (starts > 1) exit 4
            if (!ended) exit 3
            cut = -1
            for (i = 1; i <= n; i++) {
                if (lines[i] ~ /^[ \t]*$/) continue
                match(lines[i], /^[ \t]*/)
                if (cut < 0 || RLENGTH < cut) cut = RLENGTH
            }
            if (cut < 0) cut = 0
            first = 1
            while (first <= n && lines[first] ~ /^[ \t]*$/) first++
            while (n >= first && lines[n] ~ /^[ \t]*$/) n--
            for (i = first; i <= n; i++) print (lines[i] ~ /^[ \t]*$/ ? "" : substr(lines[i], cut + 1))
        }' "$1"
}

for readme in "$@"; do
    # Each fenced block: its marker (or none), its opening line number, and its body in a file.
    rm -f "$work"/block-*
    awk -v out="$work/block-" -v bad="$work/bad" '
        function indent_of(text) { match(text, /^[ \t]*/); return RLENGTH }
        {
            # A blockquote holds blocks too: read each line less its `>` markers.
            line = $0
            while (match(line, /^[ \t]*>[ ]?/)) line = substr(line, RLENGTH + 1)
        }
        !fence && line ~ /^[ \t]*<!-- snippet: [^ ]+#[^ ]+ -->[ \t]*$/ {
            marker = line; sub(/^[ \t]*<!-- snippet: /, "", marker); sub(/ -->[ \t]*$/, "", marker)
            blank = 0; next
        }
        !fence && match(line, /^[ \t]*(```+|~~~+)/) {
            fence = 1; count++
            opened = RLENGTH
            pad = indent_of(line)
            mark = substr(line, pad + 1, opened - pad)
            lang = substr(line, opened + 1); gsub(/[ \t]/, "", lang)
            printf "%s %d %s\n", (marker == "" ? "-" : marker), NR, (lang == "" ? "-" : lang) > (out count ".meta")
            printf "" > (out count ".body")
            marker = ""; next
        }
        fence {
            bare = line; gsub(/^[ \t]+|[ \t]+$/, "", bare)
            # After a closing fence, as after a blank line, an indented line starts a code block.
            if (length(bare) >= length(mark) && bare ~ ("^" substr(mark, 1, 1) "+$")) { fence = 0; blank = 1; next }
            cut = indent_of(line); if (cut > pad) cut = pad
            print substr(line, cut + 1) > (out count ".body")
            next
        }
        tolower(line) ~ /<pre[ >]|<pre$/ { print NR ": a <pre> block" > bad; marker = ""; next }
        line ~ /^[ \t]*$/ { blank = 1; next }
        # A nested list item is indented, but it is not code.
        blank && line ~ /^(    |\t)/ && line !~ /^[ \t]+([-*+]|[0-9]+[.)])([ \t]|$)/ {
            print NR ": an indented code block" > bad
        }
        # After a heading, an indented line starts a code block, blank line or not.
        line ~ /^ {0,3}#+([ \t]|$)/ { blank = 1; marker = ""; next }
        { blank = 0; marker = "" }' "$root/$readme"
    if [ -s "$work/bad" ]; then
        while IFS= read -r what; do
            echo "FAIL $readme:$what, which the check cannot tie to an example: fence it and mark it"
        done < "$work/bad"
        failed=1
        rm -f "$work/bad"
    fi
    for meta in "$work"/block-*.meta; do
        [ -e "$meta" ] || continue
        read -r marker line lang < "$meta"
        body="${meta%.meta}.body"
        where="$readme:$line"
        if [ "$marker" = "-" ]; then
            echo "FAIL $where: a code block with no snippet marker"
            failed=1
            continue
        fi
        file="${marker%%#*}"
        name="${marker#*#}"
        if [ ! -f "$root/$file" ]; then
            echo "FAIL $where: $file is not a file"
            failed=1
            continue
        fi
        got=0
        region "$root/$file" "$name" > "$work/region" || got=$?
        case $got in
            0) ;;
            2) echo "FAIL $where: $file has no region $name"; failed=1; continue ;;
            3) echo "FAIL $where: $file's region $name has no end"; failed=1; continue ;;
            *) echo "FAIL $where: $file marks region $name more than once"; failed=1; continue ;;
        esac
        if ! diff "$work/region" "$body" > "$work/diff"; then
            echo "FAIL $where: differs from $file#$name (< source, > README)"
            cat "$work/diff"
            failed=1
        fi
    done
done
if [ "$failed" -eq 0 ]; then
    echo "ok every README code block is its example's"
fi
exit "$failed"
