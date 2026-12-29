#!/usr/bin/env bash
# scripts/app.sh run: an app made from the template, opened on an iOS simulator made for this run and
# deleted at its end, still there after a few seconds. A screenshot goes to the path given, if any:
#   platform/tests/template-sim/run.sh [screenshot.png]
# Run it under any lock that keeps other simulator runs out.
set -euo pipefail
root="$(cd "$(dirname "$0")/../../.." && pwd)"
work=$(mktemp -d)
device=$(xcrun simctl create "View platform template" "iPhone Air")
trap 'xcrun simctl shutdown "$device" > /dev/null 2>&1 || true; xcrun simctl delete "$device"; rm -rf "$work"' EXIT

"$root/scripts/app.sh" new "$work/app" "My First App" > /dev/null
launched=$("$root/scripts/app.sh" run "$work/app" "$device")
sleep 5
kill -0 "${launched##* }" || {
    echo "FAIL the app is gone: $launched"
    exit 1
}
if [ $# -gt 0 ]; then xcrun simctl io "$device" screenshot "$1" > /dev/null 2>&1; fi
echo "ok a new app opens on a simulator"
