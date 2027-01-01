#!/usr/bin/env bash
# packages/ui's SwiftUI half on a platform that is none of ours (platform.roc), whose state is its host's own
# (Harness/main.swift): two views Roc draws in one window, on this Mac. SWIFT_FROM=<folder> takes the Swift and the
# glue from there, as a release's `ui` package has them, and not from this repository.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
root="$(cd "$here/../../../.." && pwd)"
from=${SWIFT_FROM:-$root}
fakes="$root/platform/tests/contacts/Harness"
roc="${ROC:-$root/scripts/roc.sh}"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

"$roc" build --opt=dev --target=arm64mac --output="$work/app.a" "$here/app.roc" > /dev/null
"$roc" glue "$from/glue/SwiftGlue.roc" "$work" "$here/platform.roc" > /dev/null
clang -c -Wall -Wextra -Werror "$fakes/Runtime.c" -o "$work/Runtime.o"
swiftc -swift-version 6 -warnings-as-errors -target arm64-apple-macos15.0 -import-objc-header "$here/Harness/Bridging.h" -I "$work" \
    "$work/RocGlue.swift" "$from/packages/view/host/ViewPatch.swift" "$from"/packages/ui/{host,ready,controls}/*.swift \
    "$here/Harness/main.swift" "$fakes/FakeChecks.swift" "$work/Runtime.o" "$work/app.a" -o "$work/embed-test" 2> "$work/swiftc.log" || {
    cat "$work/swiftc.log" >&2
    exit 1
}
"$work/embed-test"
