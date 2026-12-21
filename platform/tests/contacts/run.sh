#!/usr/bin/env bash
# The generic platform's effects (platform/): builds the contacts example against it, generates
# its Swift glue, compiles the host (platform/host) with a fake address book, and runs it.
# Then checks that an answer sent back for the wrong kind of request (refused/WrongAnswer.swift),
# or twice (refused/AnsweredTwice.swift), does not compile.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
platform="$(cd "$here/../.." && pwd)"
root="$(cd "$platform/.." && pwd)"
package="$root/packages/tree"
roc="${ROC:-$root/scripts/roc.sh}"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

"$roc" test "$platform/examples/contacts/main.roc" > /dev/null
# The example with Settings left out of its services: its own Roc tests must stop at the button
# that opens Settings, naming the service, as the platform would on a phone. (A copy beside the
# example, so its relative paths hold; removed on exit.)
undeclared="$platform/examples/contacts/undeclared-check.roc"
trap 'rm -rf "$work" "$undeclared"' EXIT
sed 's/^services = \[AddressBook, Settings, FileImport\]$/services = [AddressBook, FileImport]/' "$platform/examples/contacts/main.roc" > "$undeclared"
if grep -qx 'services = \[AddressBook, Settings, FileImport\]' "$undeclared"; then
    echo "FAIL the undeclared copy still declares Settings" >&2
    exit 1
fi
if "$roc" test "$undeclared" > "$work/undeclared.log" 2>&1; then
    echo "FAIL an undeclared Settings passed the example's Roc tests" >&2
    exit 1
fi
if ! grep -q "the app asks the host for Settings, which program.services does not declare" "$work/undeclared.log"; then
    echo "FAIL the undeclared Settings failed the Roc tests, but not by name:" >&2
    cat "$work/undeclared.log" >&2
    exit 1
fi
echo "ok the fake host stops on a service the app did not declare"
# A test that gives the fake host no answer for a question its app asks stops, naming the kind.
sed 's/program, \[Status(Full), Fetched(Read({ reach: All, cards: \[ada\] }))\]).book == Listed/program, [Status(Full)]).book == Listed/' "$platform/examples/contacts/main.roc" > "$undeclared"
if "$roc" test "$undeclared" > "$work/unanswered.log" 2>&1; then
    echo "FAIL a read with no Fetched answer passed the example's Roc tests" >&2
    exit 1
fi
if ! grep -q "the app reads the contacts, and the test gives the fake host no Fetched answer" "$work/unanswered.log"; then
    echo "FAIL the read with no answer failed the Roc tests, but not by name:" >&2
    cat "$work/unanswered.log" >&2
    exit 1
fi
echo "ok the fake host stops on a question the test gives no answer for"
# A test that gives the fake host two answers of one kind stops, naming the kind.
sed 's/program, \[Status(Full), Fetched(Read({ reach: All, cards: \[ada\] }))\]).book == Listed/program, [Status(Full), Status(Denied), Fetched(Read({ reach: All, cards: [ada] }))]).book == Listed/' "$platform/examples/contacts/main.roc" > "$undeclared"
if "$roc" test "$undeclared" > "$work/twice-answered.log" 2>&1; then
    echo "FAIL two Status answers passed the example's Roc tests" >&2
    exit 1
fi
if ! grep -q "the test gives the fake host more than one Status answer: give one" "$work/twice-answered.log"; then
    echo "FAIL two Status answers failed the Roc tests, but not by name:" >&2
    cat "$work/twice-answered.log" >&2
    exit 1
fi
echo "ok the fake host stops on two answers of one kind"
"$roc" build --opt=dev --target=arm64mac --output="$work/app.a" "$platform/examples/contacts/main.roc" > /dev/null
"$roc" glue "$root/glue/SwiftGlue.roc" "$work" "$platform/main.roc" > /dev/null
clang -c -Wall -Wextra -Werror "$here/Harness/Runtime.c" -o "$work/Runtime.o"
# RocThread's debug path paints its stack with the tree package's C (TreeDiff.c), which includes the
# glue's header by name, so clang compiles it.
clang -c -Wall -Wextra -Werror -I "$work" "$package/host/TreeDiff.c" -o "$work/TreeDiff.o"
host=("$work/RocGlue.swift" "$package/host/TreePatch.swift" "$package/host/RocThread.swift" "$platform/host/TreeApp.swift" "$platform/host/AddressBookService.swift" "$platform/host/SettingsService.swift" "$platform/host/FileImportService.swift" "$platform/host/StorageService.swift" "$platform/host/DatesService.swift" "$platform/host/NotificationsService.swift" "$platform/host/NotificationPlan.swift" "$platform/host/ServiceUsage.swift")
# A debug build (-D DEBUG), as an app's tests are: the typed boxes count what their deinit frees.
swiftc -swift-version 6 -warnings-as-errors -D DEBUG -import-objc-header "$here/Harness/Bridging.h" \
    -I "$work" -I "$package/host" "${host[@]}" "$platform/examples/contacts/ios/Shown.swift" "$here/Harness/FakeAddressBook.swift" "$here/Harness/FakeSettings.swift" "$here/Harness/FakeFileImport.swift" "$here/Harness/FakeStorage.swift" "$here/Harness/FakeDates.swift" "$here/Harness/FakeNotifications.swift" "$platform/host/LiveAddressBook.swift" "$platform/host/FileReading.swift" "$platform/host/PickerWatch.swift" "$here/Harness/main.swift" \
    "$work/Runtime.o" "$work/TreeDiff.o" "$work/app.a" -o "$work/contacts-test" 2> "$work/swiftc.log" || {
    cat "$work/swiftc.log" >&2
    exit 1
}
"$work/contacts-test"
# An app that declares the address book, launched with no words for iOS to show, stops at launch
# naming the key. (The subshell keeps the shell's trap report in the log.)
if ("$work/contacts-test" no-usage; exit $?) > "$work/no-usage.log" 2>&1; then
    echo "FAIL launched with no NSContactsUsageDescription" >&2
    exit 1
fi
if ! grep -q "Info.plist has no NSContactsUsageDescription" "$work/no-usage.log"; then
    echo "FAIL the launch with no words stopped, but not naming the key:" >&2
    cat "$work/no-usage.log" >&2
    exit 1
fi
echo "ok a launch with no NSContactsUsageDescription stops, naming it"
# An app that takes vCards opened into it, launched with an Info.plist that declares none, stops
# at launch naming the type.
if ("$work/contacts-test" no-document-types; exit $?) > "$work/no-types.log" 2>&1; then
    echo "FAIL launched with no CFBundleDocumentTypes" >&2
    exit 1
fi
if ! grep -q "Info.plist's CFBundleDocumentTypes do not match program.opening: public.vcard is taken but not declared" "$work/no-types.log"; then
    echo "FAIL the launch with no document types stopped, but not naming the type:" >&2
    cat "$work/no-types.log" >&2
    exit 1
fi
echo "ok a launch whose Info.plist declares no type the app takes stops, naming it"

if swiftc -swift-version 6 -typecheck -import-objc-header "$here/Harness/Bridging.h" -I "$work" -I "$package/host" \
    "${host[@]}" "$here/refused/WrongAnswer.swift" 2> "$work/refused.log"; then
    echo "FAIL a read's answer sent for a question about access compiled" >&2
    exit 1
fi
if ! grep -q "cannot convert value of type 'ReadWork' to expected argument type 'AccessWork'" "$work/refused.log"; then
    echo "FAIL the wrong answer was refused, but not for its kind of work:" >&2
    cat "$work/refused.log" >&2
    exit 1
fi
echo "ok a read's answer sent for a question about access does not compile"
if swiftc -swift-version 6 -emit-sil -wmo -o /dev/null -import-objc-header "$here/Harness/Bridging.h" -I "$work" -I "$package/host" \
    "${host[@]}" "$here/refused/AnsweredTwice.swift" 2> "$work/twice.log"; then
    echo "FAIL a question about access answered twice compiled" >&2
    exit 1
fi
if ! grep -q "'work' consumed more than once" "$work/twice.log"; then
    echo "FAIL the second answer was refused, but not as a second use of the box:" >&2
    cat "$work/twice.log" >&2
    exit 1
fi
echo "ok a question about access answered twice does not compile"
