#!/usr/bin/env bash
# Tests scripts/draw-only.sh: each way to build a node without Draw fails it; matching on a node,
# a comment, Draw's builders and the allowed LayoutFixture.roc pass; and the gallery
# example passes as it is.
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
failed=0

# `expect_run name want contents`: draw-only.sh on a directory holding one Page.roc of
# `contents` (or the file named by `file`) exits `want` (0 passes, 1 fails).
expect_run() {
    local name=$1 want=$2 contents=$3 file=${4:-Page.roc}
    rm -rf "$work/app" && mkdir "$work/app"
    printf '%s\n' "$contents" > "$work/app/$file"
    local got=0
    "$root/scripts/draw-only.sh" "$work/app" > /dev/null 2>&1 || got=$?
    if [ "$got" -eq "$want" ]; then
        echo "ok   $name"
    else
        echo "FAIL $name: exited $got, wanted $want"
        failed=1
    fi
}

expect_run "Tree.element fails" 1 'x = Tree.element("ui-text", [], [])'
expect_run "Tree.hearing fails" 1 'x = Tree.hearing("ui-button", [], [], [])'
expect_run "an Element built fails" 1 '	Element({ tag: "ui-box", key: "", attrs: [], on: [], kids: [] })'
expect_run "a raw Text child fails" 1 'x = Draw.vstack({}, [Text("hi")])'
expect_run "a Text built after a match arrow fails" 1 '		Shown => Text("hi")'
expect_run "a match on Element and Text passes" 0 '		Element({ kids, .. }) => kids.join_map(texts_of)
		Text(words) => [words]
		(Text(_), _) => crash "test"'
expect_run "a comment passes" 0 '## built with Text("…") by hand once'
expect_run "Draw's builders pass" 0 'x = Draw.box({}, Draw.text("hi", {}))'
expect_run "a raw Text holding => fails" 1 'x = Draw.vstack({}, [Text("a => b")])'
expect_run "a raw Text after a string holding # fails" 1 'x = Draw.vstack({}, [Draw.text("#", {}), Text("raw")])'
expect_run "a qualified Tree.Node.Text fails" 1 'x = Tree.Node.Text("raw")'
expect_run "a qualified Tree.Node.Element fails" 1 'x = Tree.Node.Element({ tag: "ui-box", key: "", attrs: [], on: [], kids: [] })'
expect_run "Tree.element called in parentheses fails" 1 'x = (Tree.element)("ui-spacer", [], [])'
expect_run "Tree.element as a value fails" 1 'mk = Tree.element'
expect_run "tree.Tree imported under an alias fails" 1 'import tree.Tree as T'
expect_run "tree.Tree imported as itself passes" 0 'import tree.Tree'
expect_run "=>, # and Text( inside strings pass" 0 'x = Draw.text("a => Text(b) # c", {})
y = Draw.text("say \"Text(\" => ok", {})'
expect_run "a qualified pattern passes" 0 '		Tree.Node.Text(words) => [words]'
expect_run "LayoutFixture.roc is allowed" 0 'x = Element({ tag: "ui-vstack" })' LayoutFixture.roc

got=0
"$root/scripts/draw-only.sh" > /dev/null 2>&1 || got=$?
if [ "$got" -eq 0 ]; then echo "ok   the gallery builds only through Draw"; else echo "FAIL the gallery: exited $got"; failed=1; fi
exit "$failed"
