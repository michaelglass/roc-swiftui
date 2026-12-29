#!/usr/bin/env bash
# Builds the memo example (app.roc on platform.roc), generates its glue, compiles its host
# (main.swift) with packages/view's MemoSlot and MemoChecks, in a debug build, and runs it: the
# first turn makes the sum, a new label keeps it, and a new number makes it again.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
root="$(cd "$here/../../../.." && pwd)"
view="$root/packages/view"
roc="${ROC:-$root/scripts/roc.sh}"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

"$roc" build --opt=dev --target=arm64mac --output="$work/app.a" "$here/app.roc" > /dev/null
"$roc" glue "$root/glue/SwiftGlue.roc" "$work" "$here/platform.roc" > /dev/null
# readme: runtime
clang -c -Wall -Wextra -Werror -I "$work" "$view/runtime/Runtime.c" -o "$work/Runtime.o"
# readme: end
swiftc -swift-version 6 -warnings-as-errors -D DEBUG -import-objc-header "$work/roc_swift_abi.h" \
    "$work/RocGlue.swift" "$view/host/MemoSlot.swift" "$view/host/MemoChecks.swift" "$here/main.swift" \
    "$work/Runtime.o" "$work/app.a" -o "$work/memo" 2> "$work/swiftc.log" || {
    cat "$work/swiftc.log" >&2
    exit 1
}
"$work/memo" > "$work/shown"
diff - "$work/shown" <<'SHOWN' || { echo "FAIL the memo example showed other turns (< wanted, > got)" >&2; exit 1; }
Sum: 6 (made)
Total: 6 (kept)
Total: 10 (made)
SHOWN
echo "ok the memo example: made, kept, made again"
