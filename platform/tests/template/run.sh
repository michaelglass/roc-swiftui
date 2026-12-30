#!/usr/bin/env bash
# scripts/app.sh: an app made from the template, tested, built for the simulator, and built from its
# Xcode project for a phone (unsigned).
set -euo pipefail
root="$(cd "$(dirname "$0")/../../.." && pwd)"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
app="$work/my app"

"$root/scripts/app.sh" new "$app" "My First App" > /dev/null
"${ROC:-$root/scripts/roc.sh}" test "$app/main.roc" > /dev/null
echo "ok a new app passes its own test"
if "$root/scripts/app.sh" new "$app" "Again" > /dev/null 2>&1; then
    echo "FAIL a folder that is there was written over"
    exit 1
fi
echo "ok a folder that is there is left alone"
"$root/scripts/app.sh" build "$app" "$app/build/simulator.app"
[ -x "$app/build/simulator.app/MyFirstApp" ]
echo "ok it builds for the simulator"
if otool -L "$app/build/simulator.app/MyFirstApp" | grep -E "/(Contacts|UserNotifications)\.framework"; then
    echo "FAIL it links a service it does not use"
    exit 1
fi
echo "ok it links no service it does not use"
"$root/scripts/app.sh" project "$app" > /dev/null
xcodebuild build -project "$app/build/ios/MyFirstApp.xcodeproj" -scheme MyFirstApp -configuration Release \
    -destination generic/platform=iOS -derivedDataPath "$work/derived" CODE_SIGNING_ALLOWED=NO > "$work/build.log" 2>&1 || {
    grep -E "error" "$work/build.log" >&2 || tail -30 "$work/build.log" >&2
    exit 1
}
echo "ok its Xcode project builds for a phone"
