#!/usr/bin/env bash
# Builds the gallery for the iOS simulator, without Xcode:
#   platform/examples/gallery/ios/build.sh <app bundle>   (say build/GalleryExample.app)
# Roc builds the app for macOS, the view package's ios-archive.sh makes that archive linkable for
# iOS, the glue is generated from the platform, and swiftc compiles the platform's host, the view
# and ui packages' host halves, and this example's slots and app against the iOS simulator SDK,
# into a signed bundle with this Info.plist.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
platform="$(cd "$here/../../.." && pwd)"
root="$(cd "$platform/.." && pwd)"
view="$root/packages/view"
ui="$root/packages/ui"
roc="${ROC:-$root/scripts/roc.sh}"
app=${1:?usage: build.sh <app bundle>}
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
sdk=$(xcrun --sdk iphonesimulator --show-sdk-path)
target=arm64-apple-ios18.0-simulator

"$roc" build --opt=dev --target=arm64mac --output="$work/mac.a" "$platform/examples/gallery/main.roc" > /dev/null
"$view/scripts/ios-archive.sh" "$work/mac.a" "$work/app.a" > /dev/null
"$roc" glue "$root/glue/SwiftGlue.roc" "$work" "$platform/main.roc" > /dev/null
"$root/scripts/services.sh" "$work/app.a" "$work/services"
"$root/scripts/controls.sh" "$work/app.a" "$work/controls"
source "$platform/tests/host-files.sh"
# readme: runtime
clang -c -target "$target" -isysroot "$sdk" -Wall -Wextra -Werror -I "$work" "$view/runtime/Runtime.c" -o "$work/Runtime.o"
# readme: end
rm -rf "$app"
mkdir -p "$app"
cp "$here/Info.plist" "$app/Info.plist"
swiftc -swift-version 6 -warnings-as-errors -parse-as-library -target "$target" -sdk "$sdk" \
    -import-objc-header "$platform/host/Bridging.h" -I "$work" -I "$view/host" \
    "${host[@]}" "$work"/services/*.swift "$ui"/host/*.swift "$work"/controls/*.swift "$here/GallerySlot.swift" "$ui/ready/ReadyClock.swift" "$platform/ios/ReadyApp.swift" "$platform/ios/ReadyNatives.swift" \
    "$work/Runtime.o" "$work/app.a" \
    -o "$app/$(/usr/libexec/PlistBuddy -c 'Print CFBundleExecutable' "$here/Info.plist")" 2> "$work/swiftc.log" || {
    cat "$work/swiftc.log" >&2
    exit 1
}
codesign -s - "$app" 2> /dev/null
echo "build.sh: wrote $app"
