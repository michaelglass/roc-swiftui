#!/usr/bin/env bash
# The gallery's UI tests, written in Roc (platform/examples/gallery/Tour.roc), by real taps on an iOS
# simulator made for this run, and deleted at its end:
#   platform/tests/gallery-sim/run.sh
# Run it under any lock that keeps other simulator runs out.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
source "$here/../sim.sh"

# readme: write
"${ROC:-$root/scripts/roc.sh}" glue "$platform/examples/gallery/ui-tests.roc" "$work" "$platform/main.roc" > /dev/null
# readme: end
sim_project examples/gallery/main.roc
sim_build TourWindow
status=0
sim_test > "$work/test.log" 2>&1 || status=$?
grep -aE "^roc-ui-test " "$work/test.log" | sed 's/^roc-ui-test //' || true
if [ "$status" -ne 0 ]; then
    tr -s ' ' < "$work/test.log" | grep -aE "error:" | cut -c1-400 | head -10
    exit 1
fi
