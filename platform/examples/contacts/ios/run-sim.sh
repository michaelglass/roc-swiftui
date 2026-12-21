#!/usr/bin/env bash
# The contacts example on an iOS simulator with the live address book (LiveAddressBook): built for
# the simulator (build.sh), installed on a simulator made for this run (three contacts added from
# contacts.vcf: one with a birthday with its year and a home address, two born on Feb 29, with no
# year and in a leap year, one of them with a work address in a state), and launched three times:
# access granted, revoked, and never asked. Each run prints what shows; this checks it. The
# simulator is deleted at the end. Run it under any lock that keeps other simulator runs out. It
# never touches a simulator it did not make.
# The file picker is not driven here (the example has no window to show it over, and simctl
# cannot pick a file); the contacts test's fake picker covers file import.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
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
bundle=$(/usr/libexec/PlistBuddy -c "Print CFBundleIdentifier" "$here/Info.plist")
app="$work/ContactsExample.app"
"$here/build.sh" "$app" > /dev/null

device=$(xcrun simctl create "Tree platform contacts example" "iPhone Air")
xcrun simctl boot "$device"
xcrun simctl bootstatus "$device" -b > /dev/null
xcrun simctl addmedia "$device" "$here/contacts.vcf"
xcrun simctl install "$device" "$app"

failures=0
# What the app showed, launched once.
shown() {
    xcrun simctl launch --console-pty --terminate-running-process "$device" "$bundle" 2>&1 \
        | tr -d '\r' | sed -n '/^SHOWN-BEGIN$/,/^SHOWN-END$/p' | sed '1d;$d'
}

# Launches the app and checks that it showed exactly the lines given.
shows() {
    local what=$1
    shift
    local got want
    got=$(shown)
    want=$(printf '%s\n' "$@")
    if [ "$got" == "$want" ]; then
        echo "ok $what"
    else
        echo "FAIL $what: got"
        echo "$got"
        failures=$((failures + 1))
    fi
}

xcrun simctl privacy "$device" grant contacts "$bundle"
# A new simulator holds Apple's six sample contacts too: the three added must be among the rows,
# their birthdays and address read from iOS and parsed by Roc, the heading must count every row,
# and the import button ends the screen.
got=$(shown)
rows=$(($(printf '%s\n' "$got" | wc -l) - 2))
if [ "$(printf '%s\n' "$got" | head -1)" == "$rows contacts" ] \
    && [ "$(printf '%s\n' "$got" | tail -1)" == "Import a file" ] \
    && grep -qx "Ada Lovelace, +44 20 7946 0000, ada@example.com, born 10 December 1815, home: 12 St James's Square, London, SW1Y 4JH, United Kingdom (gb)" <<< "$got" \
    && grep -qx "Grace Hopper, +1 555 0100, born 29 February, work: 1 Main St, Springfield, IL, 62701, United States (us)" <<< "$got" \
    && grep -qx "Leap Day, born 29 February 2024" <<< "$got"; then
    echo "ok granted: every contact read through Roc, the three added among them with birthdays and addresses ($rows)"
else
    echo "FAIL granted: got"
    echo "$got"
    failures=$((failures + 1))
fi
xcrun simctl privacy "$device" revoke contacts "$bundle"
shows "revoked: denied, nothing read, a button to Settings" "No access: allow it in Settings, Privacy, Contacts" \
    "Open Settings" "Import a file"
xcrun simctl privacy "$device" reset contacts "$bundle"
shows "reset: never asked, a button to ask" "This app lists your contacts." "Allow access" "Import a file"
exit $((failures == 0 ? 0 : 1))
