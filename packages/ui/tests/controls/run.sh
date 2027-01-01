#!/usr/bin/env bash
# The SwiftUI controls with Swift of their own: an app's build has those its Roc uses and no others
# (scripts/controls.sh), and a value goes both ways, on this Mac.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
root="$(cd "$here/../../../.." && pwd)"
fakes="$root/platform/tests/contacts/Harness"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

"$root/scripts/roc.sh" build --opt=dev --target=arm64mac --output="$work/app.a" "$here/app.roc" > /dev/null
"$root/scripts/roc.sh" glue "$root/glue/SwiftGlue.roc" "$work" "$here/../embed/platform.roc" > /dev/null
"$root/scripts/controls.sh" "$work/app.a" "$work/controls"
clang -c -Wall -Wextra -Werror "$fakes/Runtime.c" -o "$work/Runtime.o"
swiftc -swift-version 6 -warnings-as-errors -target arm64-apple-macos15.0 \
    -import-objc-header "$here/../embed/Harness/Bridging.h" -I "$work" \
    "$work/RocGlue.swift" "$root/packages/view/host/ViewPatch.swift" "$root"/packages/ui/{host,ready}/*.swift \
    "$work"/controls/*.swift "$here/Harness/main.swift" "$fakes/FakeChecks.swift" "$work/Runtime.o" "$work/app.a" \
    -o "$work/controls-test" 2> "$work/swiftc.log" || {
    cat "$work/swiftc.log" >&2
    exit 1
}
"$work/controls-test"
