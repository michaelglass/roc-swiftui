#!/usr/bin/env bash
# Focus, scrolls, the keyboard and a long list (main.roc) on an iOS simulator made for this run, and
# deleted at its end:
#   platform/tests/screen-sim/run.sh [xcodebuild's own arguments, such as -only-testing:…]
# Run it under any lock that keeps other simulator runs out.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
source "$here/../sim.sh"

sim_project tests/screen-sim/main.roc ScreenUITests.swift
sim_build ScreenWindow
if sim_test "$@" > "$work/test.log" 2>&1; then
    grep -aE "Test Case .* passed" "$work/test.log" | sed -E 's/.*ScreenUITests ([A-Za-z]+)\].*/ok the screen: \1/'
else
    echo "FAIL the screen:"
    tr -s ' ' < "$work/test.log" | grep -aE "error:|Test Case .* (passed|failed)" | cut -c1-400 | head -30
    # No test ran: the log's end says why.
    grep -aqE "Test Case .* (passed|failed)" "$work/test.log" || tail -30 "$work/test.log" | cut -c1-400
    exit 1
fi
