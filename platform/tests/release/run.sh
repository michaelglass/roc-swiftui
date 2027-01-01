#!/usr/bin/env bash
# A release, made here and served from this Mac, used as someone would who has no copy of this
# repository: the `roc-swiftui` command alone, and a cache of Roc's that starts empty.
set -euo pipefail
root="$(cd "$(dirname "$0")/../../.." && pwd)"
work=$(mktemp -d)
server=""
trap '[ -z "$server" ] || { kill "$server"; wait "$server" 2> /dev/null || true; }; rm -rf "$work"' EXIT
port=$(python3 -c 'import socket; s = socket.socket(); s.bind(("127.0.0.1", 0)); print(s.getsockname()[1])')
export XDG_CACHE_HOME="$work/cache"
fail() { echo "FAIL $1"; exit 1; }

# Two releases that differ, so an app can move from one to the other.
mkdir "$work/served"
for version in 0.0.1 0.0.2; do
    made=$(RELEASE_URL="http://127.0.0.1:$port/$version" "$root/scripts/release.sh" make "$version")
    mv "$made" "$work/served/$version"
done
python3 -m http.server "$port" --bind 127.0.0.1 --directory "$work/served" > "$work/server.log" 2>&1 &
server=$!
for _ in $(seq 50); do curl -fs "http://127.0.0.1:$port/" > /dev/null && break; sleep 0.1; done
old="$work/served/0.0.1/roc-swiftui" new="$work/served/0.0.2/roc-swiftui"

cd "$work"
"$old" new "my app" "My First App" > /dev/null
! grep -q '"\.\./' "my app/main.roc" || fail "a new app names a folder"
"$old" test "my app" > /dev/null
echo "ok a new app is on the release by its addresses, and passes its own test"

cp -R "my app" mixed
perl -pi -e 's{(ui: "[^"]*)/0\.0\.1/ui-\w+}{$1/0.0.2/ui-other}' mixed/main.roc
if said=$("$old" check mixed 2>&1); then fail "an app on two releases was taken"; fi
grep -q "takes ui from another release" <<< "$said" || fail "it said: $said"
echo "ok an app that takes its ui from another release is refused"

"$new" upgrade "my app" > /dev/null
[ "$(grep -o '/0\.0\.2/' "my app/main.roc" | wc -l | tr -d ' ')" = 3 ] || fail "upgrade left a part behind"
"$old" check "my app" > /dev/null
echo "ok upgrade moves all three, and an older roc-swiftui still builds it"

echo "an icon" > "my app/AppIcon.icns"
"$new" build "my app" "$work/simulator.app" & simulator=$!
"$new" build-mac "my app" "$work/mac.app" & mac=$!
wait "$simulator" || fail "it does not build for the simulator"
wait "$mac" || fail "it does not build for this Mac"
[ -x "$work/simulator.app/MyFirstApp" ] && [ -x "$work/mac.app/Contents/MacOS/MyFirstApp" ]
echo "ok it builds for the simulator and for this Mac"
[ "$(/usr/libexec/PlistBuddy -c "Print CFBundleIconFile" mac.app/Contents/Info.plist)" = AppIcon ] && [ -f mac.app/Contents/Resources/AppIcon.icns ] || fail "its icon is not in the Mac app"
echo "ok its own icon is in the Mac app"

# Apple's command line tools (swiftc, clang, nm, xcrun) all look for Xcode where this says, and stop if it is not there.
no_xcode() { DEVELOPER_DIR="$work/no xcode" "$@"; }
if no_xcode xcrun --find swiftc > /dev/null 2>&1; then fail "Xcode is still found"; fi
no_xcode "$new" new bare "Bare" > /dev/null
no_xcode "$new" test bare > /dev/null || fail "without Xcode its tests do not run"
# In no one's way while it is open.
/usr/libexec/PlistBuddy -c "Add LSUIElement bool true" bare/Info.plist
no_xcode "$new" build-mac bare "$work/bare.app" || fail "it does not build for this Mac without Xcode"
codesign --verify bare.app || fail "the app made without Xcode is not signed"
otool -l bare.app/Contents/MacOS/Bare | grep -A4 LC_BUILD_VERSION | grep -q "minos 15.0" || fail "it does not say which macOS it needs"
bare.app/Contents/MacOS/Bare > bare.log 2>&1 & opened=$!
sleep 5
kill "$opened" 2> /dev/null || { cat bare.log; fail "the app made without Xcode does not stay open"; }
wait "$opened" 2> /dev/null || true
echo "ok without Xcode a new app is made, tested, built for this Mac, and opens"

# An example that keeps something, on the release.
cp -R "$root/platform/examples/kept" kept
mkdir -p kept && cp bare/Info.plist kept/Info.plist
PF=$(sed -n 's/.*platform "\([^"]*\)".*/\1/p' bare/main.roc) UI=$(grep -oE 'http[^"]*/ui-[^"]*' bare/main.roc) VIEW=$(grep -oE 'http[^"]*/view-[^"]*' bare/main.roc) \
    perl -pi -e 's{"[./]+/main\.roc"}{"$ENV{PF}"} if /platform "/; s{"[./]+/packages/ui/roc/main\.roc"}{"$ENV{UI}"}; s{"[./]+/packages/view/roc/main\.roc"}{"$ENV{VIEW}"}' kept/main.roc
no_xcode "$new" build-mac kept "$work/kept.app" || fail "an app that keeps something does not build without Xcode"
[ "$(plutil -extract RocServices json -o - kept.app/Contents/Info.plist)" = '["storage"]' ] || fail "its Info.plist does not name the one service it uses"
[ "$(plutil -extract RocServices json -o - bare.app/Contents/Info.plist)" = '[]' ] || fail "an app that uses no service names some"
echo "ok without Xcode an app is started with the services it uses"

OPT=speed no_xcode "$new" build-mac bare "$work/fast.app" || fail "an optimised app does not build without Xcode"
# What a debug build says of a stack used past its budget.
grep -q "KB of stack, and may use" "bare.app/Contents/MacOS/Bare" || fail "a debug build has lost its checks"
if grep -q "KB of stack, and may use" "fast.app/Contents/MacOS/Bare"; then fail "an optimised app keeps a debug build's checks"; fi
"fast.app/Contents/MacOS/Bare" > fast.log 2>&1 & opened=$!
sleep 5
kill "$opened" 2> /dev/null || { cat fast.log; fail "the optimised app does not stay open"; }
wait "$opened" 2> /dev/null || true
echo "ok without Xcode an app is optimised, and opens"

# The command of one release, and an app on another.
"$old" new older "Older" > /dev/null
OPT=speed no_xcode "$new" build-mac older "$work/older.app" || fail "a newer roc-swiftui does not build an older release's app without Xcode"
echo "ok without Xcode a newer roc-swiftui builds an app on an older release"

# The ui package by itself, on a platform that is not this one.
mkdir ui-alone && tar -xf "$work"/served/0.0.2/ui-*.tar.zst -C ui-alone
SWIFT_FROM="$work/ui-alone" bash "$root/packages/ui/tests/embed/run.sh" > embed.log 2>&1 || { cat embed.log; fail "the ui package's Swift does not draw for another platform"; }
echo "ok the ui package draws for a platform that is not this one"

mkdir bare/mac && echo "import SwiftUI" > bare/mac/Own.swift
if said=$(no_xcode "$new" build-mac bare "$work/own.app" 2>&1); then fail "an app with Swift of its own was built without Xcode"; fi
grep -q "needs Xcode" <<< "$said" || fail "it said: $said"
echo "ok an app with Swift of its own is told it needs Xcode"

"$new" check "$root/platform/template" > /dev/null
echo "ok an app on a checkout is built by that checkout"
