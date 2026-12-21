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
	## none: a contact may have no name at all), and its phone numbers and email addresses, each
	## possibly none.
	Contact := { id : AddressBook.ContactId, name : AddressBook.Name, phones : List(Str), emails : List(Str) }.{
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

	## A read, as the host answers it: the contacts the app may see, with how much of the address
	## book they are (the host knows at the moment it reads); refused, with why; or failed, with why.
	Fetched := [Read(AddressBook.Read), Refused(AddressBook.Refusal), Failed(Str)]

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
			Read(read) => Ok(read)
			Refused(NotDetermined) => Err(NotAllowed(NotAsked({})))
			Refused(Restricted) => Err(NotAllowed(Restricted))
			Refused(Denied) => Err(NotAllowed(Denied))
			Failed(why) => Err(Failed(why))
		}
}
