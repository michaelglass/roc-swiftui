#!/usr/bin/env bash
# Makes a Roc app's macOS archive linkable for iOS: a device or a simulator.
#   packages/view/scripts/ios-archive.sh <macOS archive> <iOS archive>
# Roc can only target arm64mac today (roc-lang/roc#13561), so an app on this package is built for
# macOS (`roc build --target=arm64mac --output=<macOS archive> …`), and this strips the macOS
# LC_BUILD_VERSION stamp from each object (the workaround from that issue); the linker accepts
# unstamped objects for iOS. The simulator link still warns "no platform load command found ...
# assuming: iOS-simulator"; the proper fix is a real iOS target in the Roc compiler.
set -euo pipefail
mac=${1:?usage: ios-archive.sh <macOS archive> <iOS archive>}
out=${2:?usage: ios-archive.sh <macOS archive> <iOS archive>}
# Both paths may be relative to where this runs: the archive is read from a directory of its own.
mac="$(cd "$(dirname "$mac")" && pwd)/$(basename "$mac")"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
members=$(ar t "$mac" | grep -c '\.o$' || true)
if [ "$members" -eq 0 ]; then
    echo "ios-archive: $mac holds no objects: nothing to make linkable" >&2
    exit 1
fi
(cd "$work" && ar x "$mac")
extracted=$(find "$work" -name '*.o' | wc -l | tr -d ' ')
if [ "$members" != "$extracted" ]; then
    echo "ios-archive: $mac has $members objects but $extracted extracted (duplicate names?)" >&2
    exit 1
fi
for object in "$work"/*.o; do
    vtool -remove-build-version macos -output "$object" "$object"
done
mkdir -p "$(dirname "$out")"
rm -f "$out"
libtool -static -D -o "$out" "$work"/*.o
echo "ios-archive: wrote $out ($extracted objects, macOS build stamp stripped)"
