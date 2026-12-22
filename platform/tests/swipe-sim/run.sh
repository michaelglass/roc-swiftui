#!/usr/bin/env bash
# The gallery's swiped card under a finger, on an iOS simulator made for this run:
#   platform/tests/swipe-sim/run.sh [xcodebuild's own arguments, such as -only-testing:…]
# Roc builds the gallery, the glue is generated, XcodeGen makes a project from project.yml with
# them, and xcodebuild builds the app and runs its UI test (SwipeUITests.swift). The simulator is
# deleted at the end. Run it under any lock that keeps other simulator runs out. It never touches a
# simulator it did not make.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
source "$here/../sim.sh"

sim_project examples/gallery/main.roc SwipeUITests.swift
sim_build GalleryWindow
if sim_test "$@" > "$work/test.log" 2>&1; then
    grep -aE "Test Case .* passed" "$work/test.log" | sed -E 's/.*SwipeUITests ([A-Za-z]+)\].*/ok a finger on the card: \1/'
else
    echo "FAIL the swiped card:"
    tr -s ' ' < "$work/test.log" | grep -aE "error:|Test Case .* (passed|failed)" | cut -c1-400 | head -30
    # No test ran: the log's end says why.
    grep -aqE "Test Case .* (passed|failed)" "$work/test.log" || tail -30 "$work/test.log" | cut -c1-400
    exit 1
fi
