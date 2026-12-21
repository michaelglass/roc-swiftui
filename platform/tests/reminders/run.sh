#!/usr/bin/env bash
# Notifications, through their example (platform/examples/reminders): the example's Roc tests, then
# the app built, its glue generated and the platform's host compiled with the contacts test's fakes,
# and run. The live notifications need a phone: platform/tests/reminders-sim.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
platform="$(cd "$here/../.." && pwd)"
root="$(cd "$platform/.." && pwd)"
tree="$root/packages/tree"
example="$platform/examples/reminders"
fakes="$platform/tests/contacts/Harness"
roc="${ROC:-$root/scripts/roc.sh}"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

"$roc" test "$example/main.roc" > /dev/null
echo "ok the reminders' Roc tests"
"$roc" build --opt=dev --target=arm64mac --output="$work/app.a" "$example/main.roc" > /dev/null
"$roc" glue "$root/glue/SwiftGlue.roc" "$work" "$platform/main.roc" > /dev/null
clang -c -Wall -Wextra -Werror "$fakes/Runtime.c" -o "$work/Runtime.o"
clang -c -Wall -Wextra -Werror -I "$work" "$tree/host/TreeDiff.c" -o "$work/TreeDiff.o"
swiftc -swift-version 6 -warnings-as-errors -D DEBUG -import-objc-header "$fakes/Bridging.h" \
    -I "$work" -I "$tree/host" "$work/RocGlue.swift" "$tree/host/TreePatch.swift" "$tree/host/RocThread.swift" \
    "$platform/host/TreeApp.swift" "$platform"/host/*Service.swift "$platform/host/ServiceUsage.swift" "$platform/host/NotificationPlan.swift" \
    "$platform/examples/contacts/ios/Shown.swift" "$fakes"/Fake*.swift \
    "$here/Harness/main.swift" "$work/Runtime.o" "$work/TreeDiff.o" "$work/app.a" \
    -o "$work/reminders-test" 2> "$work/swiftc.log" || {
    cat "$work/swiftc.log" >&2
    exit 1
}
"$work/reminders-test"
