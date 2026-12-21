## The person's address book (iOS's Contacts; named so its Swift type does not hide Apple's
## `Contacts` framework), behind iOS's permission prompt. What the app may do depends on what
## the person allowed (`Access`), and each thing it may do is a value only an answer of the
## host's carries: an `Asker` comes only with `NotAsked`, a `Reader` only with `Full` or
## `Limited`. So an app cannot write a read before access was granted, or a question after access
## was decided: there is no value to read or ask with. (An app can keep an `Asker` and ask again;
## iOS then answers at once with access as it stands. And Roc has no package-private, so the
## platform's own `access_of` and `read_of` are public: `platform/scripts/leave-unforged.sh`, a
## lint, keeps app code to the answers.) (`Effect.check_contacts`, `Effect.ask_contacts`, `Effect.read_contacts` are
## the effects; the host answers each as a turn of its own.)
AddressBook := [].{

	## Access as the host reports it, in iOS's own words (`CNAuthorizationStatus`): not yet asked,
	## restricted by the device's owner (parental controls, a managed phone), refused by the person,
	## granted for the contacts the person chose (iOS 18 and later), or granted for all.
	Status := [NotDetermined, Restricted, Denied, Limited, Full].{
		is_eq : _
	}

	## Access as the app sees it: each case holds what the app may do in it, and only that.
	Access := [NotAsked(AddressBook.Asker), Restricted, Denied, Limited(AddressBook.Reader), Full(AddressBook.Reader)].{
		is_eq : _
	}

	## Permission to show iOS's prompt, which shows once per install. Only `NotAsked` carries one.
	Asker :: {}.{
		is_eq : _
	}

	## Permission to read the contacts. Only `Limited` and `Full` carry one. Access can be taken away in
	## Settings while the app holds one, so a read can still come back `NotAllowed`.
	Reader :: {}.{
		is_eq : _
	}

	## A contact, with only the fields the app reads: iOS's identifier, the name iOS would show (or
	## none: a contact may have no name at all), its phone numbers and email addresses, its birthday,
	## and its postal addresses, each list possibly empty. The platform makes one from the host's
	## `Card` (`contact_of`), parsing the birthday there, once. A birthday is none (iOS holds none), a
	## real date, or `Unreadable`: iOS holds one, but its parts make no date (Feb 30, month 13, year
	## 0, a part left out), kept as iOS gave them, so an app can tell a broken birthday from none.
	Contact := { id : AddressBook.ContactId, name : AddressBook.Name, phones : List(Str), emails : List(Str), birthday : [NoBirthday, Birthday(AddressBook.Birthday), Unreadable(AddressBook.Unparsed)], addresses : List(AddressBook.PostalAddress) }.{
		is_eq : _
	}

	## A contact in the host's words, as iOS holds it: the `Contact`'s fields, but the birthday as
	## iOS's date parts (`Dated`), not yet parsed. Only the host makes one; the app reads a `Contact`.
	Card := { id : AddressBook.ContactId, name : AddressBook.Name, phones : List(Str), emails : List(Str), birthday : AddressBook.Dated, addresses : List(AddressBook.PostalAddress) }.{
		is_eq : _
	}

	## A birthday in iOS's words (`CNContact.birthday`, a `DateComponents`): none, or the parts iOS
	## holds, each given as iOS's number or left out. iOS leaves the year out of a birthday kept as
	## a month and day; nothing stops a part being out of range, or a day the month does not have.
	Dated := [Undated, Parts(AddressBook.Parts)].{
		is_eq : _
	}

	## A date's parts as iOS holds them, each given or left out.
	Parts : { year : AddressBook.Part, month : AddressBook.Part, day : AddressBook.Part }

	## A birthday iOS holds whose parts make no date, kept as iOS gave them. Only `birthday_of`
	## makes one, so its parts never make a real date.
	Unparsed :: { given : AddressBook.Parts }.{
		is_eq : _

		## The parts as iOS gave them.
		parts : AddressBook.Unparsed -> AddressBook.Parts
		parts = |unparsed| unparsed.given
	}

	## One part of a date as iOS holds it: a number, or left out.
	Part := [Given(I64), Absent].{
		is_eq : _
	}

	## A birthday that is a real date: a day the month has, in a year if one is known. Feb 29 is a
	## birthday with no year, or in a leap year. Only `Birthday.of` makes one, so none is Feb 30 or
	## the 31st of a 30-day month.
	Birthday :: { month : AddressBook.Month, day : AddressBook.Day, year : AddressBook.Year }.{
		is_eq : _

		## The birthday on `day` of `month`, in `year`, if that date exists: refused (`Impossible`)
		## when the month has no such day that year, the day is 0, or a known year is 0.
		of : AddressBook.Month, U8, AddressBook.Year -> Try(AddressBook.Birthday, [Impossible])
		of = |in_month, on_day, in_year| {
			known_year_exists =
				match in_year {
					Known(number) => number >= 1
					Unknown => Bool.True
				}
			if known_year_exists and on_day >= 1 and on_day <= in_month.days(in_year) {
				Ok({ month: in_month, day: { day: on_day }, year: in_year })
			} else {
				Err(Impossible)
			}
		}

		## The month.
		month : AddressBook.Birthday -> AddressBook.Month
		month = |birthday| birthday.month

		## The day of the month.
		day : AddressBook.Birthday -> AddressBook.Day
		day = |birthday| birthday.day

		## The year, or `Unknown` for a birthday kept as a month and day.
		year : AddressBook.Birthday -> AddressBook.Year
		year = |birthday| birthday.year
	}

	## A month of the year.
	Month := [January, February, March, April, May, June, July, August, September, October, November, December].{
		is_eq : _

		## The month's number, January 1 to December 12.
		to_u8 : AddressBook.Month -> U8
		to_u8 = |month|
			match month {
				January => 1
				February => 2
				March => 3
				April => 4
				May => 5
				June => 6
				July => 7
				August => 8
				September => 9
				October => 10
				November => 11
				December => 12
			}

		## The month numbered `number` (1 to 12), if there is one.
		from_i64 : I64 -> Try(AddressBook.Month, [NoSuchMonth])
		from_i64 = |number|
			match number {
				1 => Ok(January)
				2 => Ok(February)
				3 => Ok(March)
				4 => Ok(April)
				5 => Ok(May)
				6 => Ok(June)
				7 => Ok(July)
				8 => Ok(August)
				9 => Ok(September)
				10 => Ok(October)
				11 => Ok(November)
				12 => Ok(December)
				_ => Err(NoSuchMonth)
			}

		## How many days the month has in `year`: February has 29 in a leap year, and in a year not
		## known (a birthday on Feb 29 with no year is a real one).
		days : AddressBook.Month, AddressBook.Year -> U8
		days = |month, year|
			match month {
				February =>
					match year {
						Known(number) => if (number % 4 == 0 and number % 100 != 0) or number % 400 == 0 {
							29
						} else {
							28
						}
						Unknown => 29
					}
				April | June | September | November => 30
				January | March | May | July | August | October | December => 31
			}
	}

	## A day of a month, 1 to 31. Only `Birthday.of` makes one, with its month.
	Day :: { day : U8 }.{
		is_eq : _

		## The day's number.
		to_u8 : AddressBook.Day -> U8
		to_u8 = |day| day.day
	}

	## A birthday's year: known, or not (iOS keeps a birthday as a month and day alone).
	Year := [Known(U16), Unknown].{
		is_eq : _
	}

	## A postal address, with its fields as iOS gives them (`CNPostalAddress`), complete or not: an
	## app decides whether it is enough. iOS keeps each field as a string, and one never filled in is
	## the empty string: iOS does not tell an empty field from an absent one, so neither can this.
	## The street may hold several lines. `sub_locality` is a district within the city,
	## `sub_administrative_area` a county, `state` a state, province or prefecture: whether an
	## address needs them depends on its country. The country code is ISO 3166's two letters as iOS
	## keeps them (often lower case), or empty.
	PostalAddress := { label : AddressBook.Label, street : Str, sub_locality : Str, city : Str, sub_administrative_area : Str, state : Str, postal_code : Str, country : Str, iso_country_code : Str }.{
		is_eq : _
	}

	## The label beside a contact's field: one of iOS's own (`CNLabelHome`, `CNLabelWork`,
	## `CNLabelSchool`, `CNLabelOther`), the same in every language; one the person wrote (`Custom`,
	## as iOS shows it); or none (iOS can keep a field unlabelled).
	Label := [Home, Work, School, Other, Custom(Str), Unlabelled].{
		is_eq : _
	}

	## iOS's identifier for a contact: stable on this device, not across devices. A type of its
	## own, so it cannot be mixed up with a contact's other strings.
	ContactId := { id : Str }.{
		is_eq : _

		## The identifier's text, to key a row by.
		to_str : AddressBook.ContactId -> Str
		to_str = |contact_id| contact_id.id
	}

	## The name iOS would show for a contact, or none.
	Name := [Named(Str), Unnamed].{
		is_eq : _
	}

	## A read, as the host answers it: the contacts the app may see, in the host's words, with how
	## much of the address book they are (the host knows at the moment it reads); refused, with why;
	## or failed, with why.
	Fetched := [Read({ reach : AddressBook.Reach, cards : List(AddressBook.Card) }), Refused(AddressBook.Refusal), Failed(Str)]

	## The contacts a read gave, and how much of the address book they are.
	Read : { reach : AddressBook.Reach, contacts : List(AddressBook.Contact) }

	## How much of the address book a read reached: all of it, or the contacts the person chose
	## (limited access, iOS 18 and later).
	Reach := [All, Chosen].{
		is_eq : _
	}

	## Why the host refused a read: access as it now stands, taken away since the `Reader` was
	## given. Only the states that refuse: a refusal never says access is granted.
	Refusal := [NotDetermined, Restricted, Denied].{
		is_eq : _
	}

	## Access as a refusal leaves it, as the app sees it: never asked (reset in Settings, with an
	## `Asker` to ask again), restricted, or denied. No case holds a `Reader`, so an app cannot read
	## again on a refusal, round and round.
	Withheld := [NotAsked(AddressBook.Asker), Restricted, Denied].{
		is_eq : _
	}

	## Why a read gave no contacts: access was taken away (with what the app may do now), or the read
	## failed.
	Unread : [NotAllowed(AddressBook.Withheld), Failed(Str)]

	## Tests and the platform only (`platform/scripts/leave-unforged.sh`): access from the host's
	## words. The platform's own step, made public because Roc has no package-private: an app's
	## tests call it as the host would, and nothing else may, as it makes an `Asker` or a `Reader`.
	access_of : AddressBook.Status -> AddressBook.Access
	access_of = |status|
		match status {
			NotDetermined => NotAsked({})
			Restricted => Restricted
			Denied => Denied
			Limited => Limited({})
			Full => Full({})
		}

	## Tests and the platform only (`platform/scripts/leave-unforged.sh`): a read's answer, as the
	## app hears it. A refusal never carries a `Reader`, but a reset one carries an `Asker`.
	read_of : AddressBook.Fetched -> Try(AddressBook.Read, AddressBook.Unread)
	read_of = |fetched|
		match fetched {
			Read({ reach, cards }) => Ok({ reach, contacts: cards.map(AddressBook.contact_of) })
			Refused(NotDetermined) => Err(NotAllowed(NotAsked({})))
			Refused(Restricted) => Err(NotAllowed(Restricted))
			Refused(Denied) => Err(NotAllowed(Denied))
			Failed(why) => Err(Failed(why))
		}

	## A contact from the host's words: the birthday parsed, once, here (`birthday_of`). The app's
	## tests may call it to make the contact a card reads as.
	contact_of : AddressBook.Card -> AddressBook.Contact
	contact_of = |card| { id: card.id, name: card.name, phones: card.phones, emails: card.emails, birthday: AddressBook.birthday_of(card.birthday), addresses: card.addresses }

	## A birthday from iOS's date parts: none when iOS holds none; a `Birthday` when they make a
	## real date; else `Unreadable`, with the parts as iOS gave them (no month or day, a month not 1
	## to 12, a day the month does not have that year, a year out of 1 to 65,535). An impossible
	## date never becomes a `Birthday`.
	birthday_of : AddressBook.Dated -> [NoBirthday, Birthday(AddressBook.Birthday), Unreadable(AddressBook.Unparsed)]
	birthday_of = |dated|
		match dated {
			Undated => NoBirthday
			Parts(parts) =>
				match AddressBook.date_of(parts) {
					Ok(birthday) => Birthday(birthday)
					Err(Impossible) => Unreadable({ given: parts })
				}
		}

	## The real date iOS's parts make, if they make one.
	date_of : AddressBook.Parts -> Try(AddressBook.Birthday, [Impossible])
	date_of = |parts|
		match parts {
			{ year, month: Given(month), day: Given(day) } =>
				match (AddressBook.Month.from_i64(month), day.to_u8_try(), AddressBook.year_of(year)) {
					(Ok(in_month), Ok(on_day), Ok(in_year)) => AddressBook.Birthday.of(in_month, on_day, in_year)
					_ => Err(Impossible)
				}
			_ => Err(Impossible)
		}

	## A birthday's year from iOS's part: left out is unknown; a number must fit a `U16`
	## (`Birthday.of` refuses 0).
	year_of : AddressBook.Part -> Try(AddressBook.Year, [OutOfRange])
	year_of = |part|
		match part {
			Absent => Ok(Unknown)
			Given(number) =>
				match number.to_u16_try() {
					Ok(known) => Ok(Known(known))
					Err(_) => Err(OutOfRange)
				}
		}
}
