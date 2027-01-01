#!/usr/bin/env bash
# Random lists, each made into another (Harness/main.swift), on a small fixture app and platform:
# Roc's patches, the C diff's, and what packages/ui's host half makes of them. SEED=<number>
# tries other lists than the usual ones.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
root="$(cd "$here/../../../.." && pwd)"
view="$root/packages/view"
roc="${ROC:-$root/scripts/roc.sh}"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

"$roc" build --opt=dev --target=arm64mac --output="$work/app.a" "$here/app.roc" > /dev/null
"$roc" glue "$root/glue/SwiftGlue.roc" "$work" "$here/platform.roc" > /dev/null
clang -c -Wall -Wextra -Werror -I "$work" "$view/runtime/Runtime.c" -o "$work/Runtime.o"
clang -c -Wall -Wextra -Werror -I "$work" "$view/host/ViewDiff.c" -o "$work/ViewDiff.o"
swiftc -swift-version 6 -warnings-as-errors -D DEBUG -import-objc-header "$here/Harness/Bridging.h" \
    -I "$work" -I "$view/host" "$work/RocGlue.swift" "$view/host/ViewPatch.swift" "$view/host/LazyParts.swift" "$root"/packages/ui/{host,ready,controls}/*.swift \
    "$here"/Harness/*.swift "$work/Runtime.o" "$work/ViewDiff.o" "$work/app.a" \
    -o "$work/lists-test" 2> "$work/swiftc.log" || {
    cat "$work/swiftc.log" >&2
    exit 1
}
"$work/lists-test"
