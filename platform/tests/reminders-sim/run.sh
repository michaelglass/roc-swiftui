#!/usr/bin/env bash
# The reminders example's notifications, seen as banners, on an iOS simulator made for this run
# (about five minutes, most of it waiting for the minutes the notifications are set for):
#   platform/tests/reminders-sim/run.sh [xcodebuild's own arguments, such as -only-testing:…]
# Roc builds the example, the glue is generated, XcodeGen makes a project from project.yml with
# them, and xcodebuild builds the app and runs its UI test (RemindersUITests.swift). The simulator is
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

"$roc" build --opt=dev --target=arm64mac --output="$work/mac.a" "$platform/examples/reminders/main.roc" > /dev/null
"$tree/scripts/ios-archive.sh" "$work/mac.a" "$work/app.a" > /dev/null
"$roc" glue "$root/glue/SwiftGlue.roc" "$work" "$platform/main.roc" > /dev/null
cp "$tree/runtime/Runtime.c" "$work/Runtime.c"
mkdir "$work/project"
cp "$here/App.swift" "$here/RemindersUITests.swift" "$work/project/"
sed -e "s|WORK|$work|g" -e "s|ROOT|$root|g" "$here/project.yml" > "$work/project/project.yml"
xcodegen generate --spec "$work/project/project.yml" --quiet

device=$(xcrun simctl create "Tree platform reminders" "iPhone Air" 2> /dev/null)
xcrun simctl boot "$device"
xcrun simctl bootstatus "$device" -b > /dev/null
build=(-project "$work/project/RemindersWindow.xcodeproj" -scheme RemindersWindow
    -destination "id=$device" -derivedDataPath "$work/derived")
xcodebuild build-for-testing "${build[@]}" > "$work/build.log" 2>&1 || {
    grep -E "error|warning: .*\.swift" "$work/build.log" >&2 || tail -40 "$work/build.log" >&2
    exit 1
}
# The app is installed and the simulator started again before the test. A new simulator's
# notification service can take minutes to start on a busy Mac, and it never learns of an app
# installed before it did: iOS then shows the prompt, says "allowed", and refuses every
# notification ("Source is not authorized"; its log, "local client does not exist").
xcrun simctl install "$device" "$work/derived/Build/Products/Debug-iphonesimulator/RemindersWindow.app"
xcrun simctl shutdown "$device"
xcrun simctl boot "$device"
xcrun simctl bootstatus "$device" -b > /dev/null
if xcodebuild test-without-building "${build[@]}" "$@" > "$work/test.log" 2>&1; then
    grep -aE "Test Case .* passed" "$work/test.log" | sed -E 's/.*RemindersUITests ([A-Za-z]+)\].*/ok a notification: \1/'
else
    echo "FAIL the notifications:"
    tr -s ' ' < "$work/test.log" | grep -aE "error:|Fatal|crash|Test Case .* (passed|failed)|(StaticText|Button|Alert).*label:" | cut -c1-400 | head -40
    exit 1
fi
