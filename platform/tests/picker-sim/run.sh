#!/usr/bin/env bash
# The live document picker (platform/host/LiveFileImport.swift) and a file opened into the app,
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
platform="$(cd "$here/../.." && pwd)"
root="$(cd "$platform/.." && pwd)"
tree="$root/packages/tree"
roc="${ROC:-$root/scripts/roc.sh}"
work=$(mktemp -d)
device=""
cleanup() {
    if [ -n "$device" ]; then
        xcrun simctl shutdown "$device" > /dev/null 2>&1 || true
        xcrun simctl delete "$device" > /dev/null 2>&1 || true
    fi
    rm -rf "$work"
}
trap cleanup EXIT
bundle=example.tree-platform.contacts-window

"$roc" build --opt=dev --target=arm64mac --output="$work/mac.a" "$platform/examples/contacts/main.roc" > /dev/null
"$tree/scripts/ios-archive.sh" "$work/mac.a" "$work/app.a" > /dev/null
"$roc" glue "$root/glue/SwiftGlue.roc" "$work" "$platform/main.roc" > /dev/null
cp "$tree/runtime/Runtime.c" "$work/Runtime.c"
mkdir "$work/project"
cp "$here/App.swift" "$here/Info.plist" "$here/PickerUITests.swift" "$work/project/"
sed -e "s|WORK|$work|g" -e "s|ROOT|$root|g" "$here/project.yml" > "$work/project/project.yml"
xcodegen generate --spec "$work/project/project.yml" --quiet

device=$(xcrun simctl create "Tree platform picker" "iPhone Air")
xcrun simctl boot "$device"
xcrun simctl bootstatus "$device" -b > /dev/null
build=(-project "$work/project/ContactsWindow.xcodeproj" -scheme ContactsWindow
    -destination "id=$device" -derivedDataPath "$work/derived")
xcodebuild build-for-testing "${build[@]}" > "$work/build.log" 2>&1 || {
    grep -E "error|warning: .*\.swift" "$work/build.log" >&2 || tail -40 "$work/build.log" >&2
    exit 1
}
xcrun simctl install "$device" "$work/derived/Build/Products/Debug-iphonesimulator/ContactsWindow.app"
documents="$(xcrun simctl get_app_container "$device" "$bundle" data)/Documents"
mkdir -p "$documents"
printf 'Picked on a simulator.\n' > "$documents/notes.txt"

failures=0
ui_test() { xcodebuild test-without-building "${build[@]}" -only-testing:"ContactsWindowUITests/PickerUITests/$1"; }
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
