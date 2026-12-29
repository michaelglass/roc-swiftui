#!/usr/bin/env bash
# The ui package's example (platform/examples/gallery) on the generic platform: its Roc tests,
# then the app built, its glue generated, and the platform's host compiled with packages/ui's
# host half (the view it reads, not the SwiftUI views, which need iOS) and the gallery's slots,
# and run: every element read as the host reads it, and taps and typing sent back by route.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
platform="$(cd "$here/../.." && pwd)"
root="$(cd "$platform/.." && pwd)"
view="$root/packages/view"
ui="$root/packages/ui"
example="$platform/examples/gallery"
fakes="$platform/tests/contacts/Harness"
roc="${ROC:-$root/scripts/roc.sh}"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

"$roc" test "$example/main.roc" > /dev/null
echo "ok the gallery's Roc tests"
"$roc" build --opt=dev --target=arm64mac --output="$work/app.a" "$example/main.roc" > /dev/null
"$roc" glue "$root/glue/SwiftGlue.roc" "$work" "$platform/main.roc" > /dev/null
clang -c -Wall -Wextra -Werror "$fakes/Runtime.c" -o "$work/Runtime.o"
clang -c -Wall -Wextra -Werror -I "$work" "$view/host/ViewDiff.c" -o "$work/ViewDiff.o"
source "$here/../host-files.sh"
swiftc -swift-version 6 -warnings-as-errors -D DEBUG -import-objc-header "$fakes/Bridging.h" \
    -I "$work" -I "$view/host" "${host[@]}" "$ui/host/RocViews.swift" "$ui/host/RocElement.swift" "$ui/host/RocGenerated.swift" "$ui/host/Swipe.swift" "$ui/host/LongListRows.swift" \
    "$example/ios/GallerySlot.swift" "$fakes"/Fake*.swift "$here/Harness/main.swift" \
    "$work/Runtime.o" "$work/ViewDiff.o" "$work/app.a" -o "$work/gallery-test" 2> "$work/swiftc.log" || {
    cat "$work/swiftc.log" >&2
    exit 1
}
"$work/gallery-test"
