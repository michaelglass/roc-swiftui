#!/usr/bin/env bash
# Tests scripts/ui-helpers.sh: each helper called fails, and so does `ui.Ui` imported under
# another name; a comment or a string naming one, a longer name that starts with one, `ui.Ui`
# imported as itself, and Draw's builders pass; and platform/examples passes as it is.
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
failed=0

# `expect_run name want contents`: ui-helpers.sh on a directory holding one Page.roc of
# `contents` exits `want` (0 passes, 1 fails).
expect_run() {
    local name=$1 want=$2 contents=$3
    rm -rf "$work/app" && mkdir "$work/app"
    printf '%s\n' "$contents" > "$work/app/Page.roc"
    local got=0
    "$root/scripts/ui-helpers.sh" "$work/app" > /dev/null 2>&1 || got=$?
    if [ "$got" -eq "$want" ]; then
        echo "ok   $name"
    else
        echo "FAIL $name: exited $got, wanted $want"
        failed=1
    fi
}

expect_run "Ui.insets_word called fails" 1 'x = Ui.insets_word(All(4))'
expect_run "Ui.distribution_word called fails" 1 'x = Ui.distribution_word(Gravity)'
expect_run "Ui.frame_attrs called fails" 1 '	attrs = Ui.frame_attrs({ width: Fill, height: Auto })'
expect_run "Ui.sent called fails" 1 'x = Ui.sent(Spacing, NotSent)'
expect_run "Ui.bool_word called fails" 1 'x = Ui.bool_word(Bool.True)'
expect_run "Ui.bool_of_word called fails" 1 'x = Ui.bool_of_word("true")'
expect_run "Ui.test_attrs called fails" 1 'x = Ui.test_attrs(TestId("save"))'
expect_run "Ui.bezel_attrs_all called fails" 1 'x = Ui.bezel_attrs_all(Borderless)'
expect_run "a helper as a value fails" 1 'pad = Ui.insets_word'
expect_run "a helper after a string fails" 1 'x = Draw.text("a # b", {}).concat(Ui.frame_attrs({ width: Fill, height: Auto }))'
expect_run "a comment naming one passes" 0 '## Draw writes Ui.insets_word(p.padding) for us'
expect_run "a string naming one passes" 0 'x = Draw.text("Ui.sent(Spacing, NotSent)", {})'
expect_run "a longer name passes" 0 'x = Ui.sentence'
expect_run "ui.Ui imported as another name fails" 1 'import ui.Ui as U'
expect_run "ui.Ui imported as itself passes" 0 'import ui.Ui'
expect_run "ui.UiKit, another module, passes" 0 'import ui.UiKit as K'
expect_run "Draw's builders pass" 0 'x = Draw.hstack({ spacing: Default, padding: All(4) }, [Draw.text("hi", {})])'

got=0
"$root/scripts/ui-helpers.sh" > /dev/null 2>&1 || got=$?
if [ "$got" -eq 0 ]; then echo "ok   platform/examples calls no helper"; else echo "FAIL platform/examples: exited $got"; failed=1; fi
exit "$failed"
