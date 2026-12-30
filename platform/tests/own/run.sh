#!/usr/bin/env bash
# A service of the app's own, through its example, with a fake boat; then the example, whose Swift
# draws a view of its own, built for the iOS simulator and for this Mac.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
root="$(cd "$here/../../.." && pwd)"
built() {
    local app="$root/build/platform/own-$1.app"
    rm -rf "$app"
    "$root/scripts/app.sh" "$1" "$root/platform/examples/own" "$app"
    [ -n "$(find "$app" -name Boat -type f -perm -u+x)" ] || { echo "FAIL app.sh $1 left no program"; exit 1; }
    echo "ok the example: app.sh $1"
}
# The three share nothing, so they run at once.
"$here/../harness.sh" own & harness=$!
built build & phone=$!
built build-mac & mac=$!
status=0
for part in "$harness" "$phone" "$mac"; do wait "$part" || status=1; done
exit "$status"
