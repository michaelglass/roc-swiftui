#!/usr/bin/env bash
# Every generated control and modifier (packages/ui/controls), drawn one after another in a window:
#   packages/ui/tests/every/run.sh [simulator]
# On this Mac those it has; on the iPhone simulator `simulator`, which is on, all of them. One that stops the app is
# named, and the rest are drawn without it.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
root="$(cd "$here/../../../.." && pwd)"
device=${1:-}
bundle=test.roc-swiftui.every
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

"$root/scripts/roc.sh" build --opt=dev --target=arm64mac --output="$work/mac.a" "$here/app.roc" > /dev/null
"$root/scripts/roc.sh" glue "$root/glue/SwiftGlue.roc" "$work" "$here/../embed/platform.roc" > /dev/null
app="$work/Every.app"
if [ -n "$device" ]; then
    "$root/packages/view/scripts/ios-archive.sh" "$work/mac.a" "$work/app.a" > /dev/null
    sdk=iphonesimulator target=arm64-apple-ios18.0-simulator contents=$app
else
    mv "$work/mac.a" "$work/app.a"
    sdk=macosx target=arm64-apple-macos15.0 contents=$app/Contents
fi
"$root/scripts/controls.sh" "$work/app.a" "$work/controls"
[ "$(find "$work/controls" -name '*.swift' | wc -l)" -eq "$(find "$root/packages/ui/controls" -name '*.swift' | wc -l)" ] || {
    echo "FAIL the test does not draw every control"
    exit 1
}
mkdir -p "$contents/MacOS"
program=$contents/Every
[ -n "$device" ] || program=$contents/MacOS/Every
xcrun --sdk "$sdk" clang -target "$target" -c "$root/platform/tests/contacts/Harness/Runtime.c" -o "$work/Runtime.o"
xcrun --sdk "$sdk" swiftc -swift-version 6 -target "$target" -parse-as-library \
    -import-objc-header "$here/../embed/Harness/Bridging.h" -I "$work" \
    "$work/RocGlue.swift" "$root/packages/view/host/ViewPatch.swift" "$root"/packages/ui/{host,ready}/*.swift \
    "$work"/controls/*.swift "$here/Harness/Draws.swift" "$work/Runtime.o" "$work/app.a" \
    -o "$program" 2> "$work/swiftc.log" || {
    grep "error" "$work/swiftc.log" | head -20 >&2
    exit 1
}
cat > "$contents/Info.plist" << PLIST
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>$bundle</string>
<key>CFBundleExecutable</key><string>Every</string>
<key>CFBundleName</key><string>Every</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleVersion</key><string>1</string>
<key>CFBundleShortVersionString</key><string>1</string>
<key>LSUIElement</key><true/>
<key>UILaunchScreen</key><dict/>
</dict></plist>
PLIST
codesign -s - "$app" 2> "$work/sign.log" || { cat "$work/sign.log" >&2; exit 1; }
if [ -n "$device" ]; then xcrun simctl install "$device" "$app"; fi

# A line for each: its number, and its name.
grep -oE '\{ name: "[^"]*", mac: Bool\.(True|False)' "$here/Every.roc" | sed -E 's/\{ name: "([^"]*)", mac: Bool\.(.*)/\2 \1/' > "$work/names"
count=$(wc -l < "$work/names" | tr -d ' ')

# `draws from`: draws from that one on, its output in the log.
draws() {
    if [ -n "$device" ]; then
        SIMCTL_CHILD_FROM=$1 SIMCTL_CHILD_TO=$count timeout 300 xcrun simctl launch --console-pty --terminate-running-process "$device" "$bundle"
    else
        FROM=$1 TO=$count timeout 300 "$program"
    fi > "$work/log" 2>&1 || true
}
from=0 stopped=0
while [ "$from" -lt "$count" ]; do
    draws "$from"
    if grep -q "^drew all" "$work/log"; then break; fi
    last=$(tr -d '\r' < "$work/log" | sed -n 's/^draws //p' | tail -1)
    [ -n "$last" ] || { tail -20 "$work/log"; echo "FAIL the app did not start"; exit 1; }
    echo "FAIL $(sed -n "$((last + 1))p" "$work/names" | cut -d' ' -f2-): $(grep -aiE "fatal|exception|assert|precondition" "$work/log" | head -1 | cut -c1-250)"
    stopped=$((stopped + 1))
    from=$((last + 1))
done
if [ -n "$device" ]; then xcrun simctl uninstall "$device" "$bundle"; fi
[ "$stopped" -eq 0 ] || exit 1
echo "ok all $count ways to draw a generated control or modifier are drawn"
