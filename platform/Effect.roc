## What an app asks of the host beside its next model, generic in the app's message: each effect
## that has an answer names the message it comes back as (`done`), and the host sends that answer
## back as a turn of its own. The app never sees the host's words: the platform turns them into what the
## app reads (`AddressBook.access_of`, `AddressBook.read_of`). It is opaque: only the functions here make one, each
## with the service its own question needs, which is what builds that service into the app.
import AddressBook
import Dates
import FileImport
import Job
import Native
import Notifications
import ScreenMove
import Service
import Storage

Effect(msg) :: { needs : Service.Need, asked : Effect.Asked(msg) }.{

	## What the host is asked to do.
	Asked(msg) := [
		## How the person has answered for the contacts so far. Shows no prompt.
		CheckContacts({ done : AddressBook.Access -> msg }),

		## iOS's prompt for the contacts.
		AskContacts({ done : AddressBook.Access -> msg }),

		## The contacts the app may see.
		ReadContacts({ done : Try(AddressBook.Read, AddressBook.Unread) -> msg }),

		## This app's page in the Settings app, where the person can change what they allowed (say,
		## after denying the contacts). No answer: the person comes back when they will.
		OpenSettings,

		## iOS's document picker, for one file the person picks.
		ImportFile({ done : FileImport.Outcome -> msg }),

		## What was last saved under a name.
		Load({ name : Str, done : Storage.Loaded -> msg }),

		## Bytes kept under a name, over what was there.
		Save({ name : Str, bytes : List(U8), done : Storage.Saved -> msg }),

		## Today's date where the person is.
		Today({ done : Dates.Date -> msg }),

		## How the person has answered for notifications so far. Shows no prompt.
		CheckNotifications({ done : Notifications.Access -> msg }),

		## iOS's prompt for notifications.
		AskNotifications({ done : Notifications.Access -> msg }),

		## The whole set of notifications to show, in place of the one before.
		ScheduleNotifications({ set : List(Notifications.Notification), done : Try(Notifications.Scheduled, Notifications.Unscheduled) -> msg }),

		## A job started, alone or in place of the one before under a name.
		Start({ job : Job(msg), place : [Alone, Latest(Str)] }),

		## The job under a name, stopped.
		Stop(Str),

		## Words for a service of the app's own. No answer: what it has to say, a listening hears.
		Tell({ to : Str, words : Str }),

		## Something asked of the screen itself.
		Move(ScreenMove),
	]

	## How the person has answered for the contacts so far; `done` makes the answer's message.
	check_contacts : (AddressBook.Access -> msg) -> Effect(msg)
	check_contacts = |done| { needs: Needs(Service.address_book), asked: CheckContacts({ done: done }) }

	## iOS's prompt for the contacts, with the asker only `NotAsked` holds.
	ask_contacts : AddressBook.Asker, (AddressBook.Access -> msg) -> Effect(msg)
	ask_contacts = |_asker, done| { needs: Needs(Service.address_book), asked: AskContacts({ done: done }) }

	## The contacts the app may see, with the reader only `Limited` and `Full` hold.
	read_contacts : AddressBook.Reader, (Try(AddressBook.Read, AddressBook.Unread) -> msg) -> Effect(msg)
	read_contacts = |_reader, done| { needs: Needs(Service.address_book), asked: ReadContacts({ done: done }) }

	## This app's page in the Settings app.
	open_settings : Effect(msg)
	open_settings = { needs: Needs(Service.settings), asked: OpenSettings }

	## iOS's document picker, for one file; `done` makes the outcome's message.
	import_file : (FileImport.Outcome -> msg) -> Effect(msg)
	import_file = |done| { needs: Needs(Service.file_import), asked: ImportFile({ done: done }) }

	## What was last saved under `name`; `done` makes the answer's message.
	load : Str, (Storage.Loaded -> msg) -> Effect(msg)
	load = |name, done| { needs: Needs(Service.storage), asked: Load({ name, done }) }

	## `bytes` kept under `name`, over what was there; `done` makes the answer's message.
	save : { name : Str, bytes : List(U8) }, (Storage.Saved -> msg) -> Effect(msg)
	save = |{ name, bytes }, done| { needs: Needs(Service.storage), asked: Save({ name, bytes, done }) }

	## Today's date where the person is; `done` makes the answer's message.
	today : (Dates.Date -> msg) -> Effect(msg)
	today = |done| { needs: Needs(Service.dates), asked: Today({ done: done }) }

	## How the person has answered for notifications so far; `done` makes the answer's message.
	check_notifications : (Notifications.Access -> msg) -> Effect(msg)
	check_notifications = |done| { needs: Needs(Service.notifications), asked: CheckNotifications({ done: done }) }

	## iOS's prompt for notifications, with the asker only `NotAsked` holds.
	ask_notifications : Notifications.Asker, (Notifications.Access -> msg) -> Effect(msg)
	ask_notifications = |_asker, done| { needs: Needs(Service.notifications), asked: AskNotifications({ done: done }) }

	## The phone shows `set`, each at its time, in place of the whole set before (an empty one
	## takes them all away), with the scheduler only `Allowed` holds.
	schedule_notifications : Notifications.Scheduler, List(Notifications.Notification), (Try(Notifications.Scheduled, Notifications.Unscheduled) -> msg) -> Effect(msg)
	schedule_notifications = |_scheduler, set, done| { needs: Needs(Service.notifications), asked: ScheduleNotifications({ set, done }) }

	## Starts `job`: a wait, a request, a listening, or background work (`Job`). Any number run at once, and
	## answer in the order they finish.
	start : Job(msg) -> Effect(msg)
	start = |job| { needs: Job.needs(job), asked: Start({ job, place: Alone }) }

	## Starts `job` as the latest under `name`: the one before under that name, if it has not
	## ended, is stopped and never heard. For a search as the person types, say.
	latest : Str, Job(msg) -> Effect(msg)
	latest = |name, job| { needs: Job.needs(job), asked: Start({ job, place: Latest(name) }) }

	## Stops the job started as the latest under `name`, if it has not ended: it is never heard.
	stop : Str -> Effect(msg)
	stop = |name| { needs: NoService, asked: Stop(name) }

	## Tells a service of the app's own `thing`. No answer: what the service has to say, a `Job.listen`
	## hears.
	tell : Native.Telling(told), told -> Effect(msg)
	tell = |service, thing| { needs: NoService, asked: Tell({ to: Native.Telling.name(service), words: Native.Telling.write(service, thing) }) }

	## Focus in the field the view names `name` (`Draw.named`), which raises its keyboard. The field may
	## come with this very turn.
	focus : Str -> Effect(msg)
	focus = |name| { needs: NoService, asked: Move(Focus(name)) }

	## The part the view names `name` scrolled to the top of what scrolls it, or as near as it goes.
	scroll_to : Str -> Effect(msg)
	scroll_to = |name| { needs: NoService, asked: Move(ScrollTo(name)) }

	## The keyboard away.
	hide_keyboard : Effect(msg)
	hide_keyboard = { needs: NoService, asked: Move(HideKeyboard) }

	## The platform only: what the host is asked to do.
	asked : Effect(msg) -> Effect.Asked(msg)
	asked = |effect| effect.asked

	## The platform only: keeps the service an effect needs in the app.
	use! : Effect(msg) => {}
	use! = |effect| Service.use!(effect.needs)
}
