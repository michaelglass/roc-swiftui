## A contacts list: checks access at launch, asks when it was never asked, and lists the
## contacts it may see, each with its birthday and postal addresses; and a button that imports a
## file the person picks and shows its size. The example of native services on the tree platform,
## one behind a permission prompt and one where picking is the permission, and its test's fixture.
app [program] { pf: platform "../../main.roc", tree: "../../../packages/tree/roc/main.roc" }

import pf.AddressBook
import pf.Dates
import pf.Effect
import pf.FakeHost
import pf.FileImport
import pf.Foreground
import pf.Service
import tree.Tree

## The address book's state and the file's, side by side: neither waits for the other.
Model : { book : Book, file : File }

## Each state holds what it can use and nothing more: only `NotAsked` can ask (it holds the
## asker), and a list is shown with how much of the address book the host read.
Book : [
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

## No file asked for yet, the picker up, what came of it, or a file opened into the app.
File : [NotImported, Picking, Imported(FileImport.Outcome), Opened(FileImport.Opened)]

## The button to ask carries the asker, so asking needs no look at the model.
## A read's answer says how much of the address book it read.
## Denied, a button opens the app's page in Settings, where the person can allow it.
## A button shows the file picker, and its outcome comes back as `Imported`.
## A vCard opened into the app (AirDrop, the Share sheet, Files' "Open in") comes as `Opened`.
Msg : [Checked(AddressBook.Access), Ask(AddressBook.Asker), Answered(AddressBook.Access), Read(Try(AddressBook.Read, AddressBook.Unread)), OpenSettings, ImportFile, Imported(FileImport.Outcome), Opened(FileImport.Opened)]

program = { init, update, view, services, opening, foreground }

# readme: services
## The native services the list uses: the address book, Settings once access is denied, and a
## file the person picks.
services : List(Service)
services = [AddressBook, Settings, FileImport]

# readme: end

# readme: opening
## The files the list takes when one is opened into it: vCards. Its Info.plist declares the same
## type, which the host checks at launch.
opening : FileImport.Opening(Msg)
opening = Takes({ type: "public.vcard", more: [], opened: |file| Opened(file) })

# readme: end

## Coming back to the app changes nothing.
foreground : Foreground(Msg)
foreground = Ignored

# readme: effects
init : () -> (Model, List(Effect(Msg)))
init = || ({ book: Checking, file: NotImported }, [Effect.check_contacts(|access| Checked(access))])

update : Model, Msg -> (Model, List(Effect(Msg)))
update = |model, msg|
	match msg {
		Checked(access) => accessed(model, access)
		Ask(asker) => ({ ..model, book: Asking }, [Effect.ask_contacts(asker, |access| Answered(access))])
		Answered(access) => accessed(model, access)
		Read(Ok(read)) => ({ ..model, book: Listed(read) }, [])
		Read(Err(NotAllowed(withheld))) => refused(model, withheld)
		Read(Err(Failed(why))) => ({ ..model, book: Broken(why) }, [])
		OpenSettings => (model, [Effect.open_settings])
		ImportFile => ({ ..model, file: Picking }, [Effect.import_file(|outcome| Imported(outcome))])
		Imported(outcome) => ({ ..model, file: Imported(outcome) }, [])
		Opened(file) => ({ ..model, file: Opened(file) }, [])
		# readme: end
	}

## What access allows: ask, say why not, or read.
accessed : Model, AddressBook.Access -> (Model, List(Effect(Msg)))
accessed = |model, access|
	match access {
		NotAsked(asker) => ({ ..model, book: NotAsked(asker) }, [])
		Denied => ({ ..model, book: Refused(Denied) }, [])
		Restricted => ({ ..model, book: Refused(Restricted) }, [])
		Full(reader) | Limited(reader) => ({ ..model, book: Reading }, [Effect.read_contacts(reader, |read| Read(read))])
	}

## Access taken away before a read: ask again if it was reset, or say why not. Nothing here can
## read, so a refusal never sends the app round again.
refused : Model, AddressBook.Withheld -> (Model, List(Effect(Msg)))
refused = |model, withheld|
	match withheld {
		NotAsked(asker) => ({ ..model, book: NotAsked(asker) }, [])
		Denied => ({ ..model, book: Refused(Denied) }, [])
		Restricted => ({ ..model, book: Refused(Restricted) }, [])
	}

## The address book above, the file below.
view : Model -> Tree.Node(Msg)
view = |model| Tree.element("ui-vstack", [], [book_view(model.book), file_view(model.file)])

book_view : Book -> Tree.Node(Msg)
book_view = |book|
	match book {
		Checking => said("Checking access to your contacts")
		NotAsked(asker) =>
			Tree.element(
				"ui-vstack",
				[],
				[
					Tree.element("ui-text", [], [Text("This app lists your contacts.")]),
					Tree.hearing("ui-button", [], [Tree.tap("action", Ask(asker))], [Text("Allow access")]),
				],
			)
		Asking => said("Asking")
		Refused(Denied) =>
			Tree.element(
				"ui-vstack",
				[],
				[
					said("No access: allow it in Settings, Privacy, Contacts"),
					Tree.hearing("ui-button", [], [Tree.tap("action", OpenSettings)], [Text("Open Settings")]),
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

## The button that shows the picker, then what came of the last pick.
file_view : File -> Tree.Node(Msg)
file_view = |file| {
	button = Tree.hearing("ui-button", [], [Tree.tap("action", ImportFile)], [Text("Import a file")])
	Tree.element("ui-vstack", [], [button].concat(file_said(file)))
}

file_said : File -> List(Tree.Node(Msg))
file_said = |file|
	match file {
		NotImported => []
		Picking => [said("Picking a file")]
		Imported(Picked({ name, bytes })) => [said("${name}: ${bytes.len().to_str()} bytes")]
		Imported(Cancelled) => [said("No file picked")]
		Imported(Unreadable(why)) => [said("Could not read the file: ${why}")]
		Opened(Received({ name, bytes })) => [said("Opened ${name}: ${bytes.len().to_str()} bytes")]
		Opened(Unreadable(why)) => [said("Could not read the file opened: ${why}")]
	}

heading : AddressBook.Reach, U64 -> Str
heading = |reach, count|
	match reach {
		All => "${count.to_str()} contacts"
		Chosen => "${count.to_str()} contacts you chose"
	}

row : AddressBook.Contact -> Tree.Node(Msg)
row = |contact| said(row_words(contact))

## A contact on one line: name, phones, emails, birthday and addresses.
row_words : AddressBook.Contact -> Str
row_words = |contact| {
	name =
		match contact.name {
			Named(words) => words
			Unnamed => "No name"
		}
	born =
		match contact.birthday {
			NoBirthday => []
			Birthday(birthday) => [born_on(birthday)]
			Unreadable(unparsed) => [unreadable_birthday(unparsed.parts())]
		}
	Str.join_with([name].concat(contact.phones).concat(contact.emails).concat(born).concat(contact.addresses.map(address_line)), ", ")
}

# readme: birthday
## A birthday as the list shows it: "born 29 February", and its year when known.
born_on : AddressBook.Birthday -> Str
born_on = |birthday| {
	day_month = "${birthday.day().to_u8().to_str()} ${month_name(birthday.month())}"
	match birthday.year() {
		Known(year) => "born ${day_month} ${year.to_str()}"
		Unknown => "born ${day_month}"
	}
}

# readme: end

## A birthday iOS holds that is no date, shown as iOS's parts, year-month-day, "?" for one left
## out: "birthday unreadable: ?-2-30".
unreadable_birthday : AddressBook.Parts -> Str
unreadable_birthday = |{ year, month, day }| {
	part = |given|
		match given {
			Given(number) => number.to_str()
			Absent => "?"
		}
	"birthday unreadable: ${part(year)}-${part(month)}-${part(day)}"
}

month_name : Dates.Month -> Str
month_name = |month|
	match month {
		January => "January"
		February => "February"
		March => "March"
		April => "April"
		May => "May"
		June => "June"
		July => "July"
		August => "August"
		September => "September"
		October => "October"
		November => "November"
		December => "December"
	}

## An address as the list shows it: its label, then each field iOS holds filled in. Whether an
## address is complete enough is this app's to decide; it shows what there is.
address_line : AddressBook.PostalAddress -> Str
address_line = |address| {
	label =
		match address.label {
			Home => "home: "
			Work => "work: "
			School => "school: "
			Other => "other: "
			Custom(words) => "${words}: "
			Unlabelled => ""
		}
	country =
		match (address.country, address.iso_country_code) {
			("", "") => []
			(named, "") => [named]
			("", code) => [code]
			(named, code) => ["${named} (${code})"]
		}
	filled = [address.street, address.sub_locality, address.city, address.sub_administrative_area, address.state, address.postal_code].keep_if(|field| field != "").concat(country)
	"${label}${Str.join_with(filled, ", ")}"
}

said : Str -> Tree.Node(Msg)
said = |words| Tree.element("ui-text", [], [Text(words)])

# ── Tests: the app driven through its effects by the platform's fake host (`FakeHost.settled`) ──
# The fake host is named only inside `expect`s: anywhere else it would forge the permission only an
# answer gives (`platform/scripts/leave-unforged.sh`). It stops on an effect of a service the app
# did not declare, as the platform does.

## Ada's card, as a host reads it: a birthday with its year, and a home address.
ada : AddressBook.Card
ada = {
	id: { id: "1" },
	name: Named("Ada Lovelace"),
	phones: ["+44 20 7946 0000"],
	emails: [],
	birthday: Parts({ year: Given(1815), month: Given(12), day: Given(10) }),
	addresses: [
		{ label: Home, street: "12 St James's Square", sub_locality: "St James's", city: "London", sub_administrative_area: "", state: "", postal_code: "SW1Y 4JH", country: "United Kingdom", iso_country_code: "gb" },
		{ label: Custom("lab"), street: "1 Main St", sub_locality: "", city: "Springfield", sub_administrative_area: "Sangamon", state: "IL", postal_code: "62701", country: "", iso_country_code: "us" },
	],
}

## A birthday on Feb 29 in iOS's words, in `year` (`Absent`: kept as a month and day).
leap_day : AddressBook.Part -> AddressBook.Dated
leap_day = |year| Parts({ year, month: Given(2), day: Given(29) })

## What the list shows for a birthday in iOS's words, or "none" when it holds none.
shown_birthday : AddressBook.Dated -> Str
shown_birthday = |dated|
	match AddressBook.birthday_of(dated) {
		NoBirthday => "none"
		Birthday(birthday) => born_on(birthday)
		Unreadable(unparsed) => unreadable_birthday(unparsed.parts())
	}

## A model with the address book still checking, and the file as given.
with_file : File -> Model
with_file = |file| { book: Checking, file }

# readme: fake-host
# Granted: checked at launch, then read, listed whole.
expect FakeHost.settled(init(), program, [Status(Full), Fetched(Read({ reach: All, cards: [ada] }))]).book == Listed({ reach: All, contacts: [AddressBook.contact_of(ada)] })
# readme: end

# Limited: the read says it reached the contacts the person chose.
expect FakeHost.settled(init(), program, [Status(Limited), Fetched(Read({ reach: Chosen, cards: [ada] }))]).book == Listed({ reach: Chosen, contacts: [AddressBook.contact_of(ada)] })

# Denied and restricted: no read is asked for, and the list says why.
expect FakeHost.settled(init(), program, [Status(Denied)]).book == Refused(Denied)
expect FakeHost.settled(init(), program, [Status(Restricted)]).book == Refused(Restricted)

# Access taken away between the permission and the read: the read's refusal brings the new access.
expect FakeHost.settled(init(), program, [Status(Full), Fetched(Refused(Denied))]).book == Refused(Denied)

# Denied, the button opens Settings and nothing else: no answer comes, and the list stays.
expect {
	denied = { book: Refused(Denied), file: NotImported }
	(next, effects) = update(denied, OpenSettings)
	next == denied and effects.len() == 1 and FakeHost.settled((next, effects), program, []) == denied
}

# Access reset in Settings before the read: the refusal brings an asker, and nothing reads again.
expect {
	match FakeHost.settled(init(), program, [Status(Full), Fetched(Refused(NotDetermined))]).book {
		NotAsked(_) => Bool.True
		_ => Bool.False
	}
}

# A contact's row: its birthday with the year, and its labelled addresses, each field as given.
expect {
	match FakeHost.settled(init(), program, [Status(Full), Fetched(Read({ reach: All, cards: [ada] }))]).book {
		Listed({ contacts: [contact], .. }) => row_words(contact) == "Ada Lovelace, +44 20 7946 0000, born 10 December 1815, home: 12 St James's Square, St James's, London, SW1Y 4JH, United Kingdom (gb), lab: 1 Main St, Springfield, Sangamon, IL, 62701, us"
		_ => Bool.False
	}
}

# Feb 29 round-trips with its year (a leap year) and without one. In a year that is not a leap
# year it is unreadable, kept as iOS gave it, and so is a day no month has, a month that is not
# one, a part left out or a year out of range. A card with no birthday reads as none.
expect shown_birthday(leap_day(Given(2024))) == "born 29 February 2024"
expect shown_birthday(leap_day(Absent)) == "born 29 February"
expect shown_birthday(leap_day(Given(2000))) == "born 29 February 2000"
expect shown_birthday(leap_day(Given(2023))) == "birthday unreadable: 2023-2-29"
expect shown_birthday(leap_day(Given(1900))) == "birthday unreadable: 1900-2-29"
expect shown_birthday(Parts({ year: Absent, month: Given(2), day: Given(30) })) == "birthday unreadable: ?-2-30"
expect shown_birthday(Parts({ year: Absent, month: Given(4), day: Given(31) })) == "birthday unreadable: ?-4-31"
expect shown_birthday(Parts({ year: Absent, month: Given(1), day: Given(31) })) == "born 31 January"
expect shown_birthday(Parts({ year: Absent, month: Given(13), day: Given(1) })) == "birthday unreadable: ?-13-1"
expect shown_birthday(Parts({ year: Absent, month: Given(0), day: Given(1) })) == "birthday unreadable: ?-0-1"
expect shown_birthday(Parts({ year: Absent, month: Given(1), day: Given(0) })) == "birthday unreadable: ?-1-0"
expect shown_birthday(Parts({ year: Absent, month: Given(1), day: Given(257) })) == "birthday unreadable: ?-1-257"
expect shown_birthday(Parts({ year: Given(0), month: Given(1), day: Given(1) })) == "birthday unreadable: 0-1-1"
expect shown_birthday(Parts({ year: Given(65536), month: Given(1), day: Given(1) })) == "birthday unreadable: 65536-1-1"
expect shown_birthday(Parts({ year: Given(-1), month: Given(1), day: Given(1) })) == "birthday unreadable: -1-1-1"
expect shown_birthday(Parts({ year: Given(2024), month: Absent, day: Given(1) })) == "birthday unreadable: 2024-?-1"
expect shown_birthday(Parts({ year: Given(2024), month: Given(1), day: Absent })) == "birthday unreadable: 2024-1-?"
expect shown_birthday(Undated) == "none"

# An unreadable birthday keeps iOS's parts exactly: none is lost.
expect {
	match AddressBook.birthday_of(Parts({ year: Given(0), month: Given(3), day: Given(14) })) {
		Unreadable(unparsed) => unparsed.parts() == { year: Given(0), month: Given(3), day: Given(14) }
		_ => Bool.False
	}
}

# An app cannot make an impossible birthday either: `Birthday.of` is the only way to one.
expect AddressBook.Birthday.of(February, 29, Unknown).is_ok()
expect AddressBook.Birthday.of(February, 29, Known(2023)).is_err()
expect AddressBook.Birthday.of(November, 31, Unknown).is_err()

# A file picked: the button shows the picker, and the outcome comes back as the message it named.
expect {
	picked = Picked({ name: "notes.txt", bytes: [104, 105] })
	(picking, effects) = update(with_file(NotImported), ImportFile)
	picking == with_file(Picking) and FakeHost.settled((picking, effects), program, [Imported(picked)]) == with_file(Imported(picked))
}

# Cancelled and unreadable come back as themselves, and each says so below the button.
expect FakeHost.settled(update(with_file(NotImported), ImportFile), program, [Imported(Cancelled)]) == with_file(Imported(Cancelled))
expect FakeHost.settled(update(with_file(NotImported), ImportFile), program, [Imported(Unreadable("gone"))]) == with_file(Imported(Unreadable("gone")))

# The fake host is given only the answers the app asks for: a file imported with the address book
# never checked needs no access answer.
expect FakeHost.settled(({ book: Checking, file: Picking }, [Effect.import_file(|outcome| Imported(outcome))]), program, [Imported(Cancelled)]) == with_file(Imported(Cancelled))

# A vCard opened into the app is heard as `Opened`, whatever the list is doing, and says so below
# the button; one that could not be read says why.
expect {
	card = Received({ name: "ada.vcf", bytes: [66, 69, 71, 73, 78] })
	FakeHost.opened(program, card).fold(with_file(Picking), |model, msg| update(model, msg).0) == with_file(Opened(card))
}
expect FakeHost.opened(program, Unreadable("gone")).fold(with_file(NotImported), |model, msg| update(model, msg).0) == with_file(Opened(Unreadable("gone")))
