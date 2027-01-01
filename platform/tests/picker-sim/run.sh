#!/usr/bin/env bash
# The live document picker (platform/live/LiveFileImport.swift) and a file opened into the app,
# on an iOS simulator made for this run, with the contacts example in a window (App.swift):
#   platform/tests/picker-sim/run.sh
# Roc builds the example, the glue is generated, XcodeGen makes a project from project.yml with
# them, and xcodebuild builds the app and its UI test. The app is installed and a text file put in
# its Documents folder, which Files shows under On My iPhone (UIFileSharingEnabled); the UI test
# (PickerUITests.swift) then cancels a picker and picks it, through the picker's search. Last, a vCard from outside the app is
# opened into it with `simctl openurl`, launching it, and the UI test finds it read. The app's
# Info.plist ranks it the vCard's Owner (the example's is Alternate): `openurl` hands a file to
# its type's owner, and iOS's Contacts would take a vCard ranked lower. The simulator is deleted at the end. Run it under any lock that keeps
# other simulator runs out. It never touches a simulator it did not make.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
source "$here/../sim.sh"

bundle=example.view-platform.contacts-window
sim_project examples/contacts/main.roc App.swift Info.plist PickerUITests.swift
sim_build ContactsWindow
xcrun simctl install "$device" "$work/derived/Build/Products/Debug-iphonesimulator/ContactsWindow.app"
documents="$(xcrun simctl get_app_container "$device" "$bundle" data)/Documents"
mkdir -p "$documents"
# A name of this run's own: the picker's search still lists files of apps that are gone, and opens none of them.
export TEST_RUNNER_PICKED="picked$(date +%s)"
printf 'Picked on a simulator.\n' > "$documents/$TEST_RUNNER_PICKED.txt"

failures=0
ui_test() { sim_test -only-testing:"ContactsWindowUITests/PickerUITests/$1"; }
if ui_test testCancel > "$work/cancel.log" 2>&1; then
    echo "ok the live picker, driven by a UI test, is cancelled"
else
    echo "FAIL the live picker's cancel:"
    tr -s ' ' < "$work/cancel.log" | grep -aE "error:|Test Case .* (passed|failed)" | head -20
    failures=$((failures + 1))
fi
# The picker finds the file only by its search, which finds it only once the simulator has
# indexed it: some minutes after it was written (on the fifth try, ten minutes, when this was
# written). Up to eight tries, two minutes apart.
picked=""
for try in 1 2 3 4 5 6 7 8; do
    if ui_test testPickAFile > "$work/pick.log" 2>&1; then
        picked=$try
        break
    fi
    sleep 120
done
if [ -n "$picked" ]; then
    echo "ok the live picker, driven by a UI test: a file picked and read (try $picked)"
else
    echo "FAIL the live picker's pick, eight tries:"
    tr -s ' ' < "$work/pick.log" | grep -aE "error:|Test Case .* (passed|failed)|(Cell|SearchField).*label:" | head -30
    failures=$((failures + 1))
fi

# A vCard from outside the app opened into it, launching it: iOS hands the app its URL.
xcrun simctl terminate "$device" "$bundle" > /dev/null 2>&1 || true
head -c 100 "$platform/examples/contacts/ios/contacts.vcf" > "$work/opened.vcf"
xcrun simctl openurl "$device" "file://$work/opened.vcf"
if ui_test testOpenedFile > "$work/opened.log" 2>&1; then
    echo "ok a vCard opened into the app (simctl openurl) is read and heard"
else
    echo "FAIL the vCard opened into the app:"
    tr -s ' ' < "$work/opened.log" | grep -aE "error:|Test Case .* (passed|failed)" | head -20
    failures=$((failures + 1))
fi
exit $((failures == 0 ? 0 : 1))
