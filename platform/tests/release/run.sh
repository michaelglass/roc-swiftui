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

"$new" check "$root/platform/template" > /dev/null
echo "ok an app on a checkout is built by that checkout"
