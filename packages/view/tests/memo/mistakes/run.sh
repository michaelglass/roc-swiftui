#!/usr/bin/env bash
# Each memo platform test pins a mistake a platform could make, and a test
# that cannot fail pins nothing. So each mistake is written here as a patch, applied to a scratch
# copy of the tree, and the tests it names must fail there, by their own assertion (a `FAIL` line)
# and not because the copy did not build. A patch that no longer applies fails too.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
root="$(cd "$here/../../../../.." && pwd)"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
export ROC="${ROC:-$root/scripts/roc.sh}"

# The mistakes, each with the tests that must fail on it.
mistakes=(
    "lets-go-of-input.patch:testHoldsItsInput"
    "compares-part.patch:testComparesTheWholeInput"
    "wrong-same.patch:testMadeWhenMovedKeptOtherwise"
    "drop-on-hide.patch:testLeavingKeepsTheData"
    "no-check.patch:testTheDebugCheckStops"
    "no-selector-check.patch:testAnAllocatingSelectorStops"
    "not-counted.patch:testARemakeOfTheSameDataIsCounted"
    "not-handed.patch:testTheViewIsHandedTheData"
    "fed-while-behind.patch:testAChangeBehindIsDrawnOnShowing"
)
for entry in "${mistakes[@]}"; do
    patch="${entry%%:*}"
    copy="$work/${patch%.patch}"
    mkdir -p "$copy/packages/view/roc" "$copy/packages/view/host" "$copy/packages/view/tests" "$copy/glue"
    cp "$root/packages/view/roc/"*.roc "$copy/packages/view/roc/"
    cp "$root/packages/view/host/MemoSlot.swift" "$root/packages/view/host/MemoChecks.swift" \
        "$copy/packages/view/host/"
    cp "$root/glue/SwiftGlue.roc" "$copy/glue/"
    cp -R "$root/packages/view/tests/memo" "$copy/packages/view/tests/"
    patch -s -p1 -d "$copy" < "$here/$patch" || {
        echo "FAIL mistake $patch: it no longer applies" >&2
        exit 1
    }
    for test in ${entry#*:}; do
        if ROOT="$copy" ONLY="$test" "$copy/packages/view/tests/memo/run.sh" > "$copy/$test.log" 2>&1; then
            echo "FAIL mistake $patch: $test passed with it written" >&2
            exit 1
        fi
        grep -q '^FAIL ' "$copy/$test.log" || {
            echo "FAIL mistake $patch: $test failed, but not by its own assertion:" >&2
            cat "$copy/$test.log" >&2
            exit 1
        }
        echo "ok mistake $patch fails $test: $(grep -m1 '^FAIL ' "$copy/$test.log")"
    done
done
