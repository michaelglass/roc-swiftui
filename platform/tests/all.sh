#!/usr/bin/env bash
# Every test of the platform and of packages/view on the Mac (`mise run platform-test`), four at a time: each works in a
# folder of its own. What each prints comes when it ends; the last lines name any that failed.
#   JOBS=<number>   that many at a time
set -euo pipefail
cd "$(dirname "$0")/../.."
logs=$(mktemp -d)
trap 'rm -rf "$logs"' EXIT

one() {
    local log
    log=$(mktemp "$1/XXXXXX")
    # A line is a script and its arguments.
    # shellcheck disable=SC2086
    if bash $2 > "$log" 2>&1; then
        printf '== %s\n%s\n' "$2" "$(< "$log")"
    else
        printf '== %s FAILED\n%s\n' "$2" "$(< "$log")"
        echo "$2" >> "$1/failed"
    fi
}
export -f one

tr '\n' '\0' << 'TESTS' | xargs -0 -n 1 -P "${JOBS:-4}" bash -c 'one "$0" "$1"' "$logs"
packages/view/examples/memo/run.sh
packages/view/tests/memo/run.sh
packages/view/tests/memo/mistakes/run.sh
packages/view/tests/lists/run.sh
packages/ui/tests/embed/run.sh
packages/ui/tests/controls/run.sh
platform/tests/counter/run.sh
platform/tests/contacts/run.sh
platform/tests/services/run.sh
platform/tests/gallery/run.sh
platform/tests/kept/run.sh
platform/tests/today/run.sh
platform/tests/stopwatch/run.sh
platform/tests/primes/run.sh
platform/tests/search/run.sh
platform/tests/shopping/run.sh
platform/tests/own/run.sh
platform/tests/template/run.sh
platform/tests/release/run.sh
platform/tests/semver/run.sh
platform/tests/background-stress/run.sh
platform/tests/unlisted/run.sh
platform/tests/reminders/run.sh
platform/tests/stack/run.sh
platform/examples/contacts/ios/build.sh build/platform/ContactsExample.app
platform/examples/gallery/ios/build.sh build/platform/GalleryExample.app
TESTS
if [ -f "$logs/failed" ]; then
    echo "all.sh: failed:" >&2
    cat "$logs/failed" >&2
    exit 1
fi
