#!/usr/bin/env bash
# The memo's tests, on a small fixture app. Builds the fixture platform's archive in place, with `Memo` from
# the package (packages/view/roc/, which the fixture's platform and app both name), generates
# its Swift glue, compiles the harness with the package's `MemoSlot` and debug checks
# (packages/view/host/) and the test allocator, and runs each test in its own process. Then
# `roc check` must refuse an effectful memo function with the message recorded in
# refused/effectful/EXPECTED.txt.
#
# ROOT names the tree to build from (mistakes/run.sh points it at a patched scratch copy);
# ONLY names one test to run, alone.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
root="${ROOT:-$(cd "$here/../../../.." && pwd)}"
fixture="$root/packages/view/tests/memo"
memo="$root/packages/view/host"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
roc="${ROC:-$root/scripts/roc.sh}"

"$roc" check "$root/packages/view/roc/Memo.roc" > /dev/null
"$roc" test "$root/packages/view/roc/Memo.roc" > /dev/null
echo "ok Memo's expects"

mkdir -p "$work/glue"
# A dev build keeps the fixture's `dbg` (its makes, counted) without a warning.
"$roc" build --opt=dev --target=arm64mac --output="$work/app.a" "$fixture/app.roc" > /dev/null
"$roc" glue "$root/glue/SwiftGlue.roc" "$work/glue" "$fixture/platform.roc" > /dev/null
# A release build compiles none of the host's debug checks in, and still compiles.
swiftc -typecheck -swift-version 6 -warnings-as-errors -import-objc-header "$work/glue/roc_swift_abi.h" \
    "$work/glue/RocGlue.swift" "$memo/MemoSlot.swift" "$memo/MemoChecks.swift"
# DEBUG: the host's debug checks are what these tests are about.
swiftc -Onone -D DEBUG -swift-version 6 -warnings-as-errors \
    -import-objc-header "$work/glue/roc_swift_abi.h" \
    "$work/glue/RocGlue.swift" "$memo/MemoSlot.swift" "$memo/MemoChecks.swift" \
    "$fixture"/Harness/*.swift \
    "$fixture/Harness/TestAlloc.c" "$work/app.a" -o "$work/harness" 2> "$work/swiftc.log" || {
    cat "$work/swiftc.log" >&2
    exit 1
}
if [ -n "${ONLY:-}" ]; then
    "$work/harness" "$ONLY"
    exit
fi
for test in $("$work/harness" --list); do
    "$work/harness" "$test"
done

# An effectful function given as a memo's `made` fails `roc check`. Its message is kept verbatim
# in EXPECTED.txt, so a different one from a new nightly is noticed; `Memo.of`'s doc quotes it.
effectful="$fixture/refused/effectful"
if "$roc" check "$effectful/app.roc" > "$work/effectful.log" 2>&1; then
    echo "FAIL refused effectful: roc check succeeded" >&2
    exit 1
fi
sed -n '/^The /,/^Hint:/p' "$work/effectful.log" | diff "$effectful/EXPECTED.txt" - > "$work/effectful.diff" || {
    echo "FAIL refused effectful: the message is not EXPECTED.txt's (- expected, + got)" >&2
    cat "$work/effectful.diff" "$work/effectful.log" >&2
    exit 1
}
# `Memo.of`'s doc comment quotes the message, line for line.
sed -n '/^	## ```$/,/^	## ```$/p' "$root/packages/view/roc/Memo.roc" | sed -e '1d' -e '$d' -e 's/^	## \{0,1\}//' | diff "$effectful/EXPECTED.txt" - > "$work/quoted.diff" || {
    echo "FAIL Memo.of's doc comment does not quote EXPECTED.txt (- expected, + quoted)" >&2
    cat "$work/quoted.diff" >&2
    exit 1
}
echo "ok refused effectful"
