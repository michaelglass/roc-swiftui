#!/usr/bin/env bash
# One example's test on the Mac:
#   platform/tests/harness.sh <example> [live service file…]
# <example> is one of platform/examples, or a test's own app (platform/tests/<example>/main.roc).
# The example's Roc tests, then the app built, its glue generated and the platform's host compiled
# with the contacts test's fakes, the live services named (files of platform/live) and the test's
# own Harness/main.swift (platform/tests/<example>), and run.
set -euo pipefail
name=$1
shift
platform="$(cd "$(dirname "$0")/.." && pwd)"
root="$(cd "$platform/.." && pwd)"
view="$root/packages/view"
fakes="$platform/tests/contacts/Harness"
roc="${ROC:-$root/scripts/roc.sh}"
app="$platform/examples/$name/main.roc"
[ -f "$platform/tests/$name/main.roc" ] && app="$platform/tests/$name/main.roc"
# An app with a server beside it is in its own folder.
[ -f "$platform/examples/$name/phone/main.roc" ] && app="$platform/examples/$name/phone/main.roc"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

"$roc" test "$app" > /dev/null
echo "ok the $name example's Roc tests"
"$roc" build --opt="${OPT:-dev}" --target=arm64mac --output="$work/app.a" "$app" > /dev/null
"$roc" glue "$root/glue/SwiftGlue.roc" "$work" "$platform/main.roc" > /dev/null
clang -c -Wall -Wextra -Werror "$fakes/Runtime.c" -o "$work/Runtime.o"
clang -c -Wall -Wextra -Werror -I "$work" "$view/host/ViewDiff.c" -o "$work/ViewDiff.o"
source "$platform/tests/host-files.sh"
for file in "$@"; do host+=("$platform/live/$file"); done
swiftc -swift-version 6 -warnings-as-errors -D DEBUG -import-objc-header "$fakes/Bridging.h" \
    -I "$work" -I "$view/host" "${host[@]}" "$platform/examples/contacts/ios/Shown.swift" "$fakes"/Fake*.swift \
    "$platform/tests/$name/Harness/main.swift" "$work/Runtime.o" "$work/ViewDiff.o" "$work/app.a" \
    -o "$work/$name-test" 2> "$work/swiftc.log" || {
    cat "$work/swiftc.log" >&2
    exit 1
}
"$work/$name-test"
