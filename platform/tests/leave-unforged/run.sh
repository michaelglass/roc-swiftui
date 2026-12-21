#!/usr/bin/env bash
# Tests platform/scripts/leave-unforged.sh: it reads the functions to refuse from the platform's
# modules; each way an app could name one outside an expect fails it; inside an expect, in a
# comment or in a string passes; an import under another name fails; and the examples pass as
# they are.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
lint="$(cd "$here/../.." && pwd)/scripts/leave-unforged.sh"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
failed=0

# `expect_run name want contents`: the lint on a directory holding one main.roc of `contents`
# exits `want` (0 passes, 1 fails).
expect_run() {
    local name=$1 want=$2 contents=$3
    rm -rf "$work/app" && mkdir "$work/app"
    printf '%s\n' "$contents" > "$work/app/main.roc"
    local got=0
    "$lint" "$work/app" > /dev/null 2>&1 || got=$?
    if [ "$got" -eq "$want" ]; then
        echo "ok   $name"
    else
        echo "FAIL $name: exited $got, wanted $want"
        failed=1
    fi
}

names=$("$lint" --names | tr '\n' ' ')
if [ "$names" = "AddressBook.access_of AddressBook.read_of FakeHost.answered FakeHost.settled FakeHost.status_in FakeHost.fetched_in FakeHost.imported_in FakeHost.loaded_in FakeHost.saved_in FakeHost.date_in FakeHost.notification_status_in FakeHost.notification_outcome_in FakeHost.returned FakeHost.opened Notifications.allowed_of Notifications.scheduled_of " ]; then
    echo "ok   the refused functions are read from the platform's modules"
else
    echo "FAIL the refused functions: $names"
    failed=1
fi

expect_run "access_of called fails" 1 'reader = AddressBook.access_of(Full)'
expect_run "read_of called fails" 1 'forged = AddressBook.read_of(Refused(Full))'
expect_run "the fake host called fails" 1 '		Ask(asker) => (Asking, [FakeHost.answered(effect, fake)])'
expect_run "the fake host called as a method fails" 1 'forged = Effect.check_contacts(|access| Checked(access)).answered([Status(Full)])'
expect_run "access_of called as a method fails" 1 'forged = status.access_of()'
expect_run "an indented definition after a one-line expect fails" 1 'expect 1 == 1
	forged_b = AddressBook.access_of(Full)'
expect_run "a method of another name passes" 0 'x = contact.id.to_str()'
expect_run "an alias of AddressBook fails" 1 'Book : AddressBook
forged_j = Book.access_of(Full)'
expect_run "allowed_of called fails" 1 'forged = Notifications.allowed_of(Allowed)'
expect_run "an alias of FakeHost fails" 1 'Fake : FakeHost
forged_m = Fake.answered(Effect.check_contacts(|access| Checked(access)), program, [Status(Full)])'
expect_run "an expect block closed by an indented brace fails what follows" 1 'expect {
	1 == 1
	}
forged_i = AddressBook.access_of(Full)'
expect_run "a type named in full passes" 0 'Reading : AddressBook.Reader'
expect_run "a Service tag of the same name passes" 0 'services : List(Service)
services = [AddressBook, Settings]'
expect_run "access_of as a value fails" 1 'forge = AddressBook.access_of'
expect_run "access_of in parentheses fails" 1 'x = (AddressBook.access_of)(Full)'
expect_run "an alias of the module fails" 1 'import pf.AddressBook as Book'
expect_run "an exposing list fails" 1 'import pf.FakeHost exposing [answered]'
expect_run "the module imported as itself passes" 0 'import pf.AddressBook
import pf.Effect'
expect_run "a one-line expect passes" 0 'expect AddressBook.access_of(Full) == Full(reader)'
expect_run "an expect block passes" 0 'expect {
	host = |effect| FakeHost.answered(effect, fake)
	settled(init(), host) == Listed
}'
expect_run "code after an expect block fails" 1 'expect {
	ok
}
forged = AddressBook.access_of(Full)'
expect_run "a comment passes" 0 '## the platform turns words into leave with AddressBook.access_of'
expect_run "a string passes" 0 'x = "AddressBook.access_of(Full)"'
expect_run "a longer name passes" 0 'x = AddressBook.access_of_mine(Full)'
expect_run "another module's function of that name passes" 0 'x = MyBook.access_of(Full)'

got=0
"$lint" > /dev/null 2>&1 || got=$?
if [ "$got" -eq 0 ]; then echo "ok   the examples take leave only from answers"; else echo "FAIL the examples: exited $got"; failed=1; fi
exit "$failed"
