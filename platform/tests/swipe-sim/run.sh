#!/usr/bin/env bash
# The gallery's swiped card under a finger, on an iOS simulator made for this run:
#   platform/tests/swipe-sim/run.sh [xcodebuild's own arguments, such as -only-testing:…]
# Roc builds the gallery, the glue is generated, XcodeGen makes a project from project.yml with
# them, and xcodebuild builds the app and runs its UI test (SwipeUITests.swift). The simulator is
# deleted at the end. Run it under any lock that keeps other simulator runs out. It never touches a
# simulator it did not make.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
platform="$(cd "$here/../.." && pwd)"
root="$(cd "$platform/.." && pwd)"
tree="$root/packages/tree"
roc="${ROC:-$root/scripts/roc.sh}"
work=$(mktemp -d)
device=""
cleanup() {
    if [ -n "$device" ]; then
        xcrun simctl shutdown "$device" > /dev/null 2>&1 || true
        xcrun simctl delete "$device" > /dev/null 2>&1 || true
    fi
    rm -rf "$work"
}
trap cleanup EXIT

"$roc" build --opt=dev --target=arm64mac --output="$work/mac.a" "$platform/examples/gallery/main.roc" > /dev/null
"$tree/scripts/ios-archive.sh" "$work/mac.a" "$work/app.a" > /dev/null
"$roc" glue "$root/glue/SwiftGlue.roc" "$work" "$platform/main.roc" > /dev/null
cp "$tree/runtime/Runtime.c" "$work/Runtime.c"
mkdir "$work/project"
cp "$here/SwipeUITests.swift" "$work/project/"
sed -e "s|WORK|$work|g" -e "s|ROOT|$root|g" "$here/project.yml" > "$work/project/project.yml"
xcodegen generate --spec "$work/project/project.yml" --quiet

device=$(xcrun simctl create "Tree platform swipe" "iPhone Air" 2> /dev/null)
xcrun simctl boot "$device"
xcrun simctl bootstatus "$device" -b > /dev/null
if xcodebuild test -project "$work/project/GalleryWindow.xcodeproj" -scheme GalleryWindow \
    -destination "id=$device" -derivedDataPath "$work/derived" "$@" > "$work/test.log" 2>&1; then
    grep -aE "Test Case .* passed" "$work/test.log" | sed -E 's/.*SwipeUITests ([A-Za-z]+)\].*/ok a finger on the card: \1/'
else
    echo "FAIL the swiped card:"
    tr -s ' ' < "$work/test.log" | grep -aE "error:|Test Case .* (passed|failed)" | cut -c1-400 | head -30
    exit 1
fi
