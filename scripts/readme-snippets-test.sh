#!/usr/bin/env bash
# Tests scripts/readme-snippets.sh on a small repository of its own: a block copied from its
# region passes, dedented and with another region's markers left out; a changed block, a block
# with no marker (a ```text one too), and a marker naming a missing, unended or twice-marked
# region fail. A fence under a list item, a ~~~ fence and a fence in a blockquote are checked like
# any other; an indented code block (after a blank line, a heading or a closing fence) and a <pre>
# block fail, and a nested list item does not. Then the repository's own READMEs pass.
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
failed=0

mkdir -p "$work/ex"
cat > "$work/ex/main.roc" <<'ROC'
main =
	# readme: body
	x = 1
	# readme: inner
	y = 2
	# readme: end

	x + y
	# readme: end

# readme: open
z = 3

# readme: twice
# readme: end
# readme: twice
# readme: end
ROC
printf '%s\n' '// readme: host' 'let a = 1' '// readme: end' > "$work/ex/main.swift"

# `expect_run name want readme`: the check on a README of `readme` exits `want` (0 passes, 1 fails).
expect_run() {
    local name=$1 want=$2 contents=$3
    printf '%s\n' "$contents" > "$work/README.md"
    local got=0
    ROOT="$work" "$root/scripts/readme-snippets.sh" README.md > "$work/out" 2>&1 || got=$?
    if [ "$got" -eq "$want" ]; then
        echo "ok   $name"
    else
        echo "FAIL $name: exited $got, wanted $want"
        cat "$work/out"
        failed=1
    fi
}

tick='```'
four='````'
expect_run "a copied block passes, dedented, other markers left out" 0 "<!-- snippet: ex/main.roc#body -->
${tick}roc
x = 1
y = 2

x + y
${tick}"
expect_run "a Swift region, by // markers, passes" 0 "<!-- snippet: ex/main.swift#host -->
${tick}swift
let a = 1
${tick}"
expect_run "a changed block fails" 1 "<!-- snippet: ex/main.swift#host -->
${tick}swift
let a = 2
${tick}"
expect_run "a block with no marker fails" 1 "${tick}roc
x = 1
${tick}"
expect_run "a marker separated from its block by prose fails" 1 "<!-- snippet: ex/main.swift#host -->
Some words.
${tick}swift
let a = 1
${tick}"
expect_run "a text block with no marker fails" 1 "${tick}text
ok counter
${tick}"
expect_run "a fence under a list item is checked, less its indent" 0 "1. A step:
   <!-- snippet: ex/main.swift#host -->
   ${tick}swift
   let a = 1
   ${tick}"
expect_run "a changed block under a list item fails" 1 "1. A step:
   <!-- snippet: ex/main.swift#host -->
   ${tick}swift
   let a = 2
   ${tick}"
expect_run "an unmarked block under a list item fails" 1 "1. A step:

   ${tick}swift
   let a = 1
   ${tick}"
expect_run "a ~~~ fence is checked" 1 "<!-- snippet: ex/main.swift#host -->
~~~swift
let a = 2
~~~"
expect_run "a ~~~ fence copied from its region passes" 0 "<!-- snippet: ex/main.swift#host -->
~~~swift
let a = 1
~~~"
expect_run "a fence of four backticks is checked" 1 "<!-- snippet: ex/main.swift#host -->
${four}swift
let a = 2
${four}"
expect_run "a fence of four backticks copied from its region passes" 0 "<!-- snippet: ex/main.swift#host -->
${four}swift
let a = 1
${four}"
expect_run "a 4-space indented code block fails" 1 "Some words.

    let a = 2"
expect_run "a <pre> block fails" 1 "<pre>
let a = 2
</pre>"
expect_run "a changed fence in a blockquote fails" 1 "> <!-- snippet: ex/main.swift#host -->
> ${tick}swift
> let a = 2
> ${tick}"
expect_run "an unmarked fence in a blockquote fails" 1 "> ${tick}swift
> let a = 1
> ${tick}"
expect_run "a fence in a blockquote copied from its region passes" 0 "> <!-- snippet: ex/main.swift#host -->
> ${tick}swift
> let a = 1
> ${tick}"
expect_run "an indented code block right after a heading fails" 1 "## A heading
    let a = 2"
expect_run "an indented code block right after a closing fence fails" 1 "<!-- snippet: ex/main.swift#host -->
${tick}swift
let a = 1
${tick}
    let a = 2"
expect_run "a nested list item indented 4 spaces after a blank line passes" 0 "- An item

    - A nested item
    1. A nested numbered item"
expect_run "a list item's own continuation line passes" 0 "1. A step that
   wraps onto a second line."
expect_run "a missing region fails" 1 "<!-- snippet: ex/main.roc#gone -->
${tick}roc
${tick}"
expect_run "an unended region fails" 1 "<!-- snippet: ex/main.roc#open -->
${tick}roc
z = 3
${tick}"
expect_run "a region marked twice fails" 1 "<!-- snippet: ex/main.roc#twice -->
${tick}roc
${tick}"
expect_run "a missing file fails" 1 "<!-- snippet: ex/none.roc#body -->
${tick}roc
${tick}"

# With no README named, it checks the root's and every one under packages/, platform/ and glue/.
printf '%s\n' "<!-- snippet: ex/main.swift#host -->" '```swift' 'let a = 1' '```' > "$work/README.md"
mkdir -p "$work/packages/x"
printf '%s\n' '```swift' 'let a = 2' '```' > "$work/packages/x/README.md"
if ROOT="$work" "$root/scripts/readme-snippets.sh" > "$work/out" 2>&1; then
    echo "FAIL a README under packages/, found by the default run: it passed"
    failed=1
elif grep -q '^FAIL packages/x/README.md:' "$work/out"; then
    echo "ok   a README under packages/ is found and checked by the default run"
else
    echo "FAIL a README under packages/, found by the default run: it failed, but not on that README"
    cat "$work/out"
    failed=1
fi

if "$root/scripts/readme-snippets.sh" > "$work/own" 2>&1; then
    echo "ok   this repository's READMEs pass"
else
    echo "FAIL this repository's READMEs"
    cat "$work/own"
    failed=1
fi
exit "$failed"
