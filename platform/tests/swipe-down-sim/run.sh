#!/usr/bin/env bash
# Cards swiped down (main.roc), under a finger, on an iOS simulator made for this run:
#   platform/tests/swipe-down-sim/run.sh [xcodebuild's own arguments, such as -only-testing:…]
# As swipe-sim, with an app of its own: the card is in no scroll and holds one. The simulator is
# deleted at the end. Run it under any lock that keeps other simulator runs out. It never touches a
# simulator it did not make.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
source "$here/../sim.sh"

sim_project tests/swipe-down-sim/main.roc SwipeDownUITests.swift
sim_build QueueWindow
if sim_test "$@" > "$work/test.log" 2>&1; then
    grep -aE "Test Case .* passed" "$work/test.log" | sed -E 's/.*SwipeDownUITests ([A-Za-z]+)\].*/ok a card swiped down: \1/'
else
    echo "FAIL the card swiped down:"
    tr -s ' ' < "$work/test.log" | grep -aE "error:|Test Case .* (passed|failed)" | cut -c1-400 | head -30
    # No test ran: the log's end says why.
    grep -aqE "Test Case .* (passed|failed)" "$work/test.log" || tail -30 "$work/test.log" | cut -c1-400
    exit 1
fi
