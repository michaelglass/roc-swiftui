## What an app asks of the host beside its next model, generic in the app's message: each effect
## that has an answer names the message it comes back as (`done`), and the host sends that answer
## back as a turn of its own. The app never sees the host's words: the platform turns them into what the
## app reads (`AddressBook.access_of`, `AddressBook.read_of`).
import AddressBook
import Dates
import FileImport
import Job
import Notifications
import ScreenMove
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

	## How the person has answered for notifications so far. Shows no prompt.
	CheckNotifications(Notifications.Access -> msg),

	## iOS's prompt for notifications. Needs the `Asker` only `NotAsked` holds.
	AskNotifications({ asker : Notifications.Asker, done : Notifications.Access -> msg }),

	## The whole set of notifications to show, in place of the one before. Needs the `Scheduler`
	## only `Allowed` holds.
	ScheduleNotifications({ scheduler : Notifications.Scheduler, set : List(Notifications.Notification), done : Try(Notifications.Scheduled, Notifications.Unscheduled) -> msg }),

	## A job started, alone or in place of the one before under a name.
	Start({ job : Job(msg), place : [Alone, Latest(Str)] }),

	## The job under a name, stopped.
	Stop(Str),

	## Words for a service of the app's own. No answer: what it has to say, a listening hears.
	Tell({ to : Str, words : Str }),

	## Something asked of the screen itself.
	Move(ScreenMove),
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

	## How the person has answered for notifications so far; `done` makes the answer's message.
	check_notifications : (Notifications.Access -> msg) -> Effect(msg)
	check_notifications = |done| CheckNotifications(done)

	## iOS's prompt for notifications, with the asker only `NotAsked` holds.
	ask_notifications : Notifications.Asker, (Notifications.Access -> msg) -> Effect(msg)
	ask_notifications = |asker, done| AskNotifications({ asker, done })

	## The phone shows `set`, each at its time, in place of the whole set before (an empty one
	## takes them all away), with the scheduler only `Allowed` holds.
	schedule_notifications : Notifications.Scheduler, List(Notifications.Notification), (Try(Notifications.Scheduled, Notifications.Unscheduled) -> msg) -> Effect(msg)
	schedule_notifications = |scheduler, set, done| ScheduleNotifications({ scheduler, set, done })

	## Starts `job`: a wait, a request, a listening, or background work (`Job`). Any number run at once, and
	## answer in the order they finish.
	start : Job(msg) -> Effect(msg)
	start = |job| Start({ job, place: Alone })

	## Starts `job` as the latest under `name`: the one before under that name, if it has not
	## ended, is stopped and never heard. For a search as the person types, say.
	latest : Str, Job(msg) -> Effect(msg)
	latest = |name, job| Start({ job, place: Latest(name) })

	## Stops the job started as the latest under `name`, if it has not ended: it is never heard.
	stop : Str -> Effect(msg)
	stop = |name| Stop(name)

	## Tells the app's own service `to` (`Service.Native`) `words`, in a form the two agree on. No
	## answer: what the service has to say, a `Job.listen` hears.
	tell : { to : Str, words : Str } -> Effect(msg)
	tell = |{ to, words }| Tell({ to, words })

	## Focus in the field the view names `name` (`Draw.named`), which raises its keyboard. The field may
	## come with this very turn.
	focus : Str -> Effect(msg)
	focus = |name| Move(Focus(name))

	## The part the view names `name` scrolled to the top of what scrolls it, or as near as it goes.
	scroll_to : Str -> Effect(msg)
	scroll_to = |name| Move(ScrollTo(name))

	## The keyboard away.
	hide_keyboard : Effect(msg)
	hide_keyboard = Move(HideKeyboard)

	## The service an effect uses: none for a wait, a move of the screen, or work done in Roc.
	service : Effect(msg) -> [Uses(Service), NoService]
	service = |effect|
		match effect {
			CheckContacts(_) | AskContacts(_) | ReadContacts(_) => Uses(AddressBook)
			OpenSettings => Uses(Settings)
			ImportFile(_) => Uses(FileImport)
			Load(_) | Save(_) => Uses(Storage)
			Today(_) => Uses(Dates)
			CheckNotifications(_) | AskNotifications(_) | ScheduleNotifications(_) => Uses(Notifications)
			Start({ job: Fetch(_), .. }) => Uses(Http)
			Start({ job: Listen({ to, .. }), .. }) | Tell({ to, .. }) => Uses(Native(to))
			Start({ job: After(_), .. }) | Start({ job: Work(_), .. }) | Stop(_) | Move(_) => NoService
		}
}
