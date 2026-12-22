#!/usr/bin/env bash
# Notifications at times typed (main.roc), seen as banners, on an iOS simulator made for this run
# (about five minutes, most of it waiting for the minutes the notifications are set for):
#   platform/tests/reminders-sim/run.sh
# Roc builds the app, the glue is generated, XcodeGen makes a project from project.yml with
# them, and xcodebuild builds the app and runs its UI test (RemindersUITests.swift). The simulator is
# deleted at the end. Run it under any lock that keeps other simulator runs out. It never touches a
# simulator it did not make.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
source "$here/../sim.sh"

sim_project tests/reminders-sim/main.roc App.swift RemindersUITests.swift
sim_build RemindersWindow
ui_test() { sim_test -only-testing:"RemindersWindowUITests/RemindersUITests/$1" > "$work/test.log" 2>&1; }
# The app is installed afresh once the simulator's notification service has answered it. A new
# simulator's service can take minutes to start on a busy Mac, and it never learns of an app
# installed before it did: iOS then shows the prompt, says "allowed", and refuses every
# notification ("Source is not authorized"; its log, "local client does not exist").
if ui_test testAnswers && xcrun simctl uninstall "$device" example.tree-platform.reminders-window && ui_test testReminders; then
    grep -aE "Test Case .* passed" "$work/test.log" | sed -E 's/.*RemindersUITests ([A-Za-z]+)\].*/ok a notification: \1/'
else
    echo "FAIL the notifications:"
    tr -s ' ' < "$work/test.log" | grep -aE "error:|Fatal|crash|Test Case .* (passed|failed)|(StaticText|Button|Alert).*label:" | cut -c1-400 | head -40
    exit 1
fi
