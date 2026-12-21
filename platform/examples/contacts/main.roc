## A contacts list: checks access at launch, asks when it was never asked, and lists the
## contacts it may see. The example of a native service with a permission prompt on the tree
## platform, and its test's fixture.
app [program] { pf: platform "../../main.roc", tree: "../../../packages/tree/roc/main.roc" }

import pf.AddressBook
import pf.Effect
import pf.FakeHost
import pf.Service
import tree.Tree

## Each state holds what it can use and nothing more: only `NotAsked` can ask (it holds the
## asker), and a list is shown with how much of the address book the host read.
Model : [
	Checking,
	NotAsked(AddressBook.Asker),
	Asking,
	Refused(Refusal),
	Reading,
	Listed(AddressBook.Read),
	Broken(Str),
]

## Why there is no list: the person said no, or the device's owner restricts it.
Refusal : [Denied, Restricted]

## The button to ask carries the asker, so asking needs no look at the model.
## A read's answer says how much of the address book it read.
## Denied, a button opens the app's page in Settings, where the person can allow it.
Msg : [Checked(AddressBook.Access), Ask(AddressBook.Asker), Answered(AddressBook.Access), Read(Try(AddressBook.Read, AddressBook.Unread)), OpenSettings]

program = { init, update, view, services }

# readme: services
## The native services the list uses: the address book, and Settings once access is denied.
services : List(Service)
services = [AddressBook, Settings]

# readme: end

# readme: effects
init : () -> (Model, List(Effect(Msg)))
init = || (Checking, [Effect.check_contacts(|access| Checked(access))])

update : Model, Msg -> (Model, List(Effect(Msg)))
update = |model, msg|
	match msg {
		Checked(access) => accessed(access)
		Ask(asker) => (Asking, [Effect.ask_contacts(asker, |access| Answered(access))])
		Answered(access) => accessed(access)
		Read(Ok(read)) => (Listed(read), [])
		Read(Err(NotAllowed(withheld))) => refused(withheld)
		Read(Err(Failed(why))) => (Broken(why), [])
		OpenSettings => (model, [Effect.open_settings])
		# readme: end
	}

## What access allows: ask, say why not, or read.
accessed : AddressBook.Access -> (Model, List(Effect(Msg)))
accessed = |access|
	match access {
		NotAsked(asker) => (NotAsked(asker), [])
		Denied => (Refused(Denied), [])
		Restricted => (Refused(Restricted), [])
		Full(reader) | Limited(reader) => (Reading, [Effect.read_contacts(reader, |read| Read(read))])
	}

## Access taken away before a read: ask again if it was reset, or say why not. Nothing here can
## read, so a refusal never sends the app round again.
refused : AddressBook.Withheld -> (Model, List(Effect(Msg)))
refused = |withheld|
	match withheld {
		NotAsked(asker) => (NotAsked(asker), [])
		Denied => (Refused(Denied), [])
		Restricted => (Refused(Restricted), [])
	}

view : Model -> Tree.Node(Msg)
view = |model|
	match model {
		Checking => said("Checking access to your contacts")
		NotAsked(asker) =>
			Tree.element(
				"ui-vstack",
				[],
				[
					Tree.element("ui-text", [], [Text("This app lists your contacts.")]),
					Tree.hearing("ui-button", [], [Tree.tap("click", Ask(asker))], [Text("Allow access")]),
				],
			)
		Asking => said("Asking")
		Refused(Denied) =>
			Tree.element(
				"ui-vstack",
				[],
				[
					said("No access: allow it in Settings, Privacy, Contacts"),
					Tree.hearing("ui-button", [], [Tree.tap("click", OpenSettings)], [Text("Open Settings")]),
				],
			)
		Refused(Restricted) => said("No access: this device does not allow it")
		Reading => said("Reading")
		Listed({ reach, contacts }) =>
			Tree.element(
				"ui-vstack",
				[],
				[said(heading(reach, contacts.len()))].concat(Tree.keyed(contacts, |contact| contact.id.to_str(), row)),
			)
		Broken(why) => said("Could not read your contacts: ${why}")
	}

heading : AddressBook.Reach, U64 -> Str
heading = |reach, count|
	match reach {
		All => "${count.to_str()} contacts"
		Chosen => "${count.to_str()} contacts you chose"
	}

row : AddressBook.Contact -> Tree.Node(Msg)
row = |contact| {
	name =
		match contact.name {
			Named(words) => words
			Unnamed => "No name"
		}
	Tree.element("ui-text", [], [Text(Str.join_with([name].concat(contact.phones).concat(contact.emails), ", "))])
}

said : Str -> Tree.Node(Msg)
said = |words| Tree.element("ui-text", [], [Text(words)])

# ── Tests: the app driven through its effects by the platform's fake host (`FakeHost.settled`) ──
# The fake host is named only inside `expect`s: anywhere else it would forge the permission only an
# answer gives (`platform/scripts/leave-unforged.sh`). It stops on an effect of a service the app
# did not declare, as the platform does.

ada : AddressBook.Contact
ada = { id: { id: "1" }, name: Named("Ada Lovelace"), phones: ["+44 20 7946 0000"], emails: [] }

# readme: fake-host
# Granted: checked at launch, then read, listed whole.
expect FakeHost.settled(init(), program, { status: Full, fetched: Read({ reach: All, contacts: [ada] }) }) == Listed({ reach: All, contacts: [ada] })
# readme: end

# Limited: the read says it reached the contacts the person chose.
expect FakeHost.settled(init(), program, { status: Limited, fetched: Read({ reach: Chosen, contacts: [ada] }) }) == Listed({ reach: Chosen, contacts: [ada] })

# Denied and restricted: no read is asked for, and the list says why.
expect FakeHost.settled(init(), program, { status: Denied, fetched: Failed("never asked") }) == Refused(Denied)
expect FakeHost.settled(init(), program, { status: Restricted, fetched: Failed("never asked") }) == Refused(Restricted)

# Access taken away between the permission and the read: the read's refusal brings the new access.
expect FakeHost.settled(init(), program, { status: Full, fetched: Refused(Denied) }) == Refused(Denied)

# Denied, the button opens Settings and nothing else: no answer comes, and the list stays.
expect {
	(next, effects) = update(Refused(Denied), OpenSettings)
	next == Refused(Denied) and effects.len() == 1 and FakeHost.settled((next, effects), program, { status: Denied, fetched: Failed("never asked") }) == Refused(Denied)
}

# Access reset in Settings before the read: the refusal brings an asker, and nothing reads again.
expect {
	match FakeHost.settled(init(), program, { status: Full, fetched: Refused(NotDetermined) }) {
		NotAsked(_) => Bool.True
		_ => Bool.False
	}
}
