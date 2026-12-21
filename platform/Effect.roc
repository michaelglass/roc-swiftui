## What an app asks of the host beside its next model, generic in the app's message: each effect
## that has an answer names the message it comes back as (`done`), and the host sends that answer
## back as a turn of its own. The app never sees the host's words: the platform turns them into what the
## app reads (`AddressBook.access_of`, `AddressBook.read_of`).
import AddressBook
import Dates
import FileImport
import Service
import Storage

Effect(msg) := [
	## How the person has answered for the contacts so far. Shows no prompt.
	CheckContacts(AddressBook.Access -> msg),

	## iOS's prompt for the contacts. Needs the `Asker` only `NotAsked` holds.
	AskContacts({ asker : AddressBook.Asker, done : AddressBook.Access -> msg }),

	## The contacts the app may see. Needs the `Reader` only `Limited` and `Full` hold.
	ReadContacts({ reader : AddressBook.Reader, done : Try(AddressBook.Read, AddressBook.Unread) -> msg }),

	## This app's page in the Settings app, where the person can change what they allowed (say,
	## after denying the contacts). No answer: the person comes back when they will.
	OpenSettings,

	## iOS's document picker, for one file the person picks. Needs no value from an earlier answer:
	## picking is the permission.
	ImportFile(FileImport.Outcome -> msg),

	## What was last saved under a name.
	Load({ name : Str, done : Storage.Loaded -> msg }),

	## Bytes kept under a name, over what was there.
	Save({ name : Str, bytes : List(U8), done : Storage.Saved -> msg }),

	## Today's date where the person is.
	Today(Dates.Date -> msg),
].{

	## How the person has answered for the contacts so far; `done` makes the answer's message.
	check_contacts : (AddressBook.Access -> msg) -> Effect(msg)
	check_contacts = |done| CheckContacts(done)

	## iOS's prompt for the contacts, with the asker only `NotAsked` holds.
	ask_contacts : AddressBook.Asker, (AddressBook.Access -> msg) -> Effect(msg)
	ask_contacts = |asker, done| AskContacts({ asker, done })

	## The contacts the app may see, with the reader only `Limited` and `Full` hold.
	read_contacts : AddressBook.Reader, (Try(AddressBook.Read, AddressBook.Unread) -> msg) -> Effect(msg)
	read_contacts = |reader, done| ReadContacts({ reader, done })

	## This app's page in the Settings app.
	open_settings : Effect(msg)
	open_settings = OpenSettings

	## iOS's document picker, for one file; `done` makes the outcome's message.
	import_file : (FileImport.Outcome -> msg) -> Effect(msg)
	import_file = |done| ImportFile(done)

	## What was last saved under `name`; `done` makes the answer's message.
	load : Str, (Storage.Loaded -> msg) -> Effect(msg)
	load = |name, done| Load({ name, done })

	## `bytes` kept under `name`, over what was there; `done` makes the answer's message.
	save : { name : Str, bytes : List(U8) }, (Storage.Saved -> msg) -> Effect(msg)
	save = |{ name, bytes }, done| Save({ name, bytes, done })

	## Today's date where the person is; `done` makes the answer's message.
	today : (Dates.Date -> msg) -> Effect(msg)
	today = |done| Today(done)

	## The service an effect uses.
	service : Effect(msg) -> Service
	service = |effect|
		match effect {
			CheckContacts(_) | AskContacts(_) | ReadContacts(_) => AddressBook
			OpenSettings => Settings
			ImportFile(_) => FileImport
			Load(_) | Save(_) => Storage
			Today(_) => Dates
		}
}
