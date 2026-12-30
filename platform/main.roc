## A platform for apps that use The Elm Architecture: the app picks its model and its message
## (`program`), and the host holds both in one box it never opens. The host starts the app,
## applies each list of changes Roc sends (patches), and hands a tap or keystroke back by the
## node's path; Roc finds its message, updates the model, draws the next view and sends the
## changes. Like Elm's `(model, Cmd msg)`, `init` and `update` return the next model with the
## effects the host is to do (`Effect`); each effect names the message its answer comes back
## as, and the host sends each answer back as a turn of its own, through the entry for that
## kind of answer. The native services an app is built with are the ones its effects need (`Service`).
platform ""
	requires {
		[Model : model, Msg : msg] for program : {
			init : () -> (model, List(Effect(msg))),
			update : model, msg -> (model, List(Effect(msg))),
			view : model -> View(msg),
			opening : FileImport.Opening(msg),
			foreground : Foreground(msg),
		}
	}
	exposes [AddressBook, Dates, Effect, FakeHost, FileImport, Foreground, Http, Job, Native, Notifications, ScreenMove, Service, Storage]
	# readme: packages
	packages {
		view: "../packages/view/roc/main.roc",
	}
	# readme: end
	provides {
		"roc_background_heard": background_heard_for_host!,
		"roc_background_heard_drop": background_heard_drop_for_host,
		"roc_background_run": background_run_for_host,
		"roc_background_run_drop": background_run_drop_for_host,
		"roc_contacts_access": contacts_access_for_host!,
		"roc_contacts_access_drop": contacts_access_drop_for_host,
		"roc_contacts_read": contacts_read_for_host!,
		"roc_contacts_read_drop": contacts_read_drop_for_host,
		"roc_dates_today": dates_today_for_host!,
		"roc_dates_today_drop": dates_today_drop_for_host,
		"roc_file_imported": file_imported_for_host!,
		"roc_file_imported_drop": file_imported_drop_for_host,
		"roc_file_opened": file_opened_for_host!,
		"roc_http_answered": http_answered_for_host!,
		"roc_http_answered_drop": http_answered_drop_for_host,
		"roc_native_drop": native_drop_for_host,
		"roc_native_ended": native_ended_for_host!,
		"roc_native_said": native_said_for_host!,
		"roc_notifications_access": notifications_access_for_host!,
		"roc_notifications_access_drop": notifications_access_drop_for_host,
		"roc_notifications_scheduled": notifications_scheduled_for_host!,
		"roc_notifications_scheduled_drop": notifications_scheduled_drop_for_host,
		# The program's entries carry its name, as roc-native-macos's carry its engine's (`roc_engine_init`).
		"roc_program_drop": drop_for_host,
		"roc_program_event": event_for_host!,
		"roc_program_init": init_for_host!,
		"roc_program_opening": opening_for_host,
		"roc_program_returned": returned_for_host!,
		"roc_storage_loaded": storage_loaded_for_host!,
		"roc_storage_loaded_drop": storage_loaded_drop_for_host,
		"roc_storage_saved": storage_saved_for_host!,
		"roc_storage_saved_drop": storage_saved_drop_for_host,
		"roc_timer_due": timer_due_for_host!,
		"roc_timer_due_drop": timer_due_drop_for_host,
		"roc_view_fixture": view_fixture_for_host,
		"roc_view_fixture_drop": view_fixture_drop_for_host,
	}
	hosted {
		"roc_same_memory": Same.memory!,
		"roc_uses_address_book": Uses.address_book!,
		"roc_uses_dates": Uses.dates!,
		"roc_uses_file_import": Uses.file_import!,
		"roc_uses_http": Uses.http!,
		"roc_uses_notifications": Uses.notifications!,
		"roc_uses_settings": Uses.settings!,
		"roc_uses_storage": Uses.storage!,
	}
	targets: {
		arm64mac: {
			inputs: [app],
			output: Archive,
		},
	}

import AddressBook
import Dates
import Effect
import FakeHost
import FileImport
import Foreground
import Http
import Job
import Native
import Notifications
import ScreenMove
import Same
import Service
import Storage
import Uses
import view.View

## What the host holds between turns: the model, and the view last drawn from it (its handlers
## are how a tap finds its message).
Held : Box({ model : Model, drawn : View.Drawn(Msg) })

## An effect as the host does it: what to do, and the app's continuation boxed, which the host
## hands back once with the answer, through the entry for that kind of answer. The asker and
## the reader stay in Roc: the host needs no permission of Roc's to ask iOS.
HostEffect := [
	CheckContacts({ work : Box(AccessWork) }),
	AskContacts({ work : Box(AccessWork) }),
	ReadContacts({ work : Box(ReadWork) }),
	OpenSettings,
	ImportFile({ work : Box(ImportWork) }),
	Load({ work : Box(LoadWork), name : Str }),
	Save({ work : Box(SaveWork), name : Str, bytes : List(U8) }),
	Today({ work : Box(TodayWork) }),
	CheckNotifications({ work : Box(AllowedWork) }),
	AskNotifications({ work : Box(AllowedWork) }),
	ScheduleNotifications({ work : Box(ScheduleWork), set : List(Notifications.Planned) }),
	Wait({ work : Box(TimerWork), milliseconds : U64, place : Place }),
	Fetch({ work : Box(HttpWork), request : Http.Request, place : Place }),
	InBackground({ work : Box(BackgroundWork), place : Place }),
	Listen({ work : Box(ListenWork), to : Str, asking : Str, place : Place }),
	Tell({ to : Str, words : Str }),
	Stop({ name : Str }),
	Move({ to : ScreenMove }),
]

## A question about access asked, until its answer comes back (`roc_contacts_access`). A box
## of a named record, so the glue gives it a Swift type of its own: no other kind of answer
## can be handed it.
AccessWork := { done : AddressBook.Access -> Msg }

## A read asked, until its answer comes back (`roc_contacts_read`).
ReadWork := { done : Try(AddressBook.Read, AddressBook.Unread) -> Msg }

## A file asked for, until its outcome comes back (`roc_file_imported`).
ImportWork := { done : FileImport.Outcome -> Msg }

## A load asked, until its answer comes back (`roc_storage_loaded`).
LoadWork := { done : Storage.Loaded -> Msg }

## A save asked, until its answer comes back (`roc_storage_saved`).
SaveWork := { done : Storage.Saved -> Msg }

## Today asked for, until its answer comes back (`roc_dates_today`).
TodayWork := { done : Dates.Date -> Msg }

## A question about notifications asked, until its answer comes back (`roc_notifications_access`).
AllowedWork := { done : Notifications.Access -> Msg }

## A set to schedule, until what came of it comes back (`roc_notifications_scheduled`).
ScheduleWork := { done : Try(Notifications.Scheduled, Notifications.Unscheduled) -> Msg }

## Whether a job stands alone or replaces the one before under a name.
Place := [Alone, Latest(Str)]

## A wait, until it is over (`roc_timer_due`). The message is boxed so the glue, which knows no
## app's `Msg`, can give the record a Swift type.
TimerWork := { msg : Box(Msg) }

## A request sent, until its answer comes back (`roc_http_answered`).
HttpWork := { done : Try(Http.Response, Http.Failure) -> Msg }

## A listening to a service of the app's own, until it ends (`roc_native_ended`): each thing the
## service says (`roc_native_said`) hands the box back, for the next.
ListenWork := { said : Str -> Msg, ended : Native.Ending -> Msg }

## A turn that something said to a listening made, and the listening, which goes on.
Listened := { turn : Turn, work : Box(ListenWork) }

## Work to run on a background thread, up to its next message (`roc_background_run`).
BackgroundWork := { run : () -> Job.Step(Msg) }

## Work that has run: the message it made, until the app hears it (`roc_background_heard`). Boxed
## as `TimerWork`'s is.
BackgroundAnswer := { msg : Box(Msg) }

## What running gave: a message, and the rest of the work if that was not the last.
BackgroundRan := { answer : Box(BackgroundAnswer), rest : [Finished, Rest({ work : Box(BackgroundWork) })] }

## The app started: what to hold, the changes that draw its first view, and its first effects.
Started := { held : Held, mount : List(U8), effects : List(HostEffect) }

## A turn: what to hold next, the changes, and the effects, in order.
Turn := { held : Held, patches : List(U8), effects : List(HostEffect) }

## A tap or keystroke: ignored (no node at the path hears it, or its handler ignores it; the box
## comes back as it went), or turned. The box is in a record because the glue takes an opaque
## box only as a record field.
EventStep := [Ignored({ held : Held }), Turned(Turn)]

## Tests only: the first view as a value, so the glue names `View` (`Roc_View`) for
## the C diff, and Roc's own mount of it, for the C diff's bytes to match.
ViewFixture := { view : View(Msg), mount : List(U8) }

## Each effect as the host does it, its service kept in the app.
for_host! : List(Effect(Msg)) => List(HostEffect)
for_host! = |effects| {
	for effect in effects {
		Effect.use!(effect)
	}
	effects.map(
		|effect|
			match Effect.asked(effect) {
				CheckContacts({ done }) => CheckContacts({ work: access_work(done) })
				AskContacts({ done }) => AskContacts({ work: access_work(done) })
				ReadContacts({ done }) => ReadContacts({ work: Box.box({ done: done }) })
				OpenSettings => OpenSettings
				ImportFile({ done }) => ImportFile({ work: Box.box({ done: done }) })
				Load({ name, done }) => Load({ work: Box.box({ done: done }), name })
				Save({ name, bytes, done }) => Save({ work: Box.box({ done: done }), name, bytes })
				Today({ done }) => Today({ work: Box.box({ done: done }) })
				CheckNotifications({ done }) => CheckNotifications({ work: Box.box({ done: done }) })
				AskNotifications({ done }) => AskNotifications({ work: Box.box({ done: done }) })
				Start({ job, place }) => job_for_host(Job.asked(job), place_for_host(place))
				Tell({ to, words }) => Tell({ to, words })
				Stop(name) => Stop({ name: name })
				Move(to) => Move({ to: to })
				ScheduleNotifications({ set, done }) => ScheduleNotifications({ work: Box.box({ done: done }), set: set.map(Notifications.planned) })
			},
	)
}

job_for_host : Job.Asked(Msg), Place -> HostEffect
job_for_host = |job, place|
	match job {
		After({ wait, msg }) => Wait({ work: Box.box({ msg: Box.box(msg) }), milliseconds: milliseconds(wait), place })
		Fetch({ request, done }) => Fetch({ work: Box.box({ done: done }), request, place })
		Work(run) => InBackground({ work: Box.box({ run: run }), place })
		Listen({ to, asking, said, ended }) => Listen({ work: Box.box({ said: said, ended: ended }), to, asking, place })
	}

place_for_host : [Alone, Latest(Str)] -> Place
place_for_host = |place|
	match place {
		Alone => Alone
		Latest(name) => Latest(name)
	}

milliseconds : Job.Wait -> U64
milliseconds = |wait|
	match wait {
		Milliseconds(count) => count
		Seconds(count) => count * 1000
	}

access_work : (AddressBook.Access -> Msg) -> Box(AccessWork)
access_work = |done| Box.box({ done: done })

## The turn from `old`, the view on the screen, to what `update` returned.
turned! : View.Drawn(Msg), (Model, List(Effect(Msg))) => Turn
turned! = |old, (model, effects)| {
	{ drawn, patches } = old.turn!((program.view)(model), Same.memory!)
	{ held: Box.box({ model, drawn }), patches, effects: for_host!(effects) }
}

## The turn a message makes.
heard! : Held, Msg => Turn
heard! = |held, msg| {
	{ model, drawn } = Box.unbox(held)
	turned!(drawn, (program.update)(model, msg))
}

## The app started: its first view's mount, and its first effects (`roc_program_init`).
init_for_host! : () => Started
init_for_host! = || {
	match program.opening {
		Closed => {}
		Takes(taking) => FileImport.Taking.use!(taking)
	}
	(model, effects) = (program.init)()
	drawn = View.Drawn.first((program.view)(model))
	{ held: Box.box({ model, drawn }), mount: drawn.mounted(), effects: for_host!(effects) }
}

## A tap or keystroke on the node at `path`, heard as the view last drawn has it
## (`roc_program_event`).
event_for_host! : Held, List(U16), Str, List(U8) => EventStep
event_for_host! = |held, path, event, payload| {
	{ drawn, .. } = Box.unbox(held)
	match drawn.heard(path, event, payload) {
		Ignored => Ignored({ held: held })
		Msg(msg) => Turned(heard!(held, msg))
	}
}

## An answer about access: the app hears it as `AddressBook.Access`, as the message its effect named.
contacts_access_for_host! : Held, Box(AccessWork), AddressBook.Status => Turn
contacts_access_for_host! = |held, work, status| heard!(held, (Box.unbox(work).done)(AddressBook.access_of(status)))

## A read's answer, as the message its effect named.
contacts_read_for_host! : Held, Box(ReadWork), AddressBook.Fetched => Turn
contacts_read_for_host! = |held, work, fetched| heard!(held, (Box.unbox(work).done)(AddressBook.read_of(fetched)))

## A file's outcome, as the message its effect named.
file_imported_for_host! : Held, Box(ImportWork), FileImport.Outcome => Turn
file_imported_for_host! = |held, work, outcome| heard!(held, (Box.unbox(work).done)(outcome))

## A load's answer, as the message its effect named.
storage_loaded_for_host! : Held, Box(LoadWork), Storage.Loaded => Turn
storage_loaded_for_host! = |held, work, loaded| heard!(held, (Box.unbox(work).done)(loaded))

## A save's answer, as the message its effect named.
storage_saved_for_host! : Held, Box(SaveWork), Storage.Saved => Turn
storage_saved_for_host! = |held, work, saved| heard!(held, (Box.unbox(work).done)(saved))

## Today's date, as the message its effect named.
dates_today_for_host! : Held, Box(TodayWork), Dates.Parts => Turn
dates_today_for_host! = |held, work, parts| heard!(held, (Box.unbox(work).done)(Dates.date_of(parts)))

## An answer about notifications: the app hears it as `Notifications.Access`, as the message its
## effect named.
notifications_access_for_host! : Held, Box(AllowedWork), Notifications.Status => Turn
notifications_access_for_host! = |held, work, status| heard!(held, (Box.unbox(work).done)(Notifications.allowed_of(status)))

## What came of scheduling a set, as the message its effect named.
notifications_scheduled_for_host! : Held, Box(ScheduleWork), Notifications.Outcome => Turn
notifications_scheduled_for_host! = |held, work, outcome| heard!(held, (Box.unbox(work).done)(Notifications.scheduled_of(outcome)))

## Background work, run up to its next message. It holds no model, so the host calls it on a thread of its own while
## turns go on (Roc's reference counts are atomic for whatever the host has held).
background_run_for_host : Box(BackgroundWork) -> BackgroundRan
background_run_for_host = |work|
	match (Box.unbox(work).run)() {
		More({ said, rest }) => { answer: Box.box({ msg: Box.box(said) }), rest: Rest({ work: Box.box({ run: rest }) }) }
		Last(msg) => { answer: Box.box({ msg: Box.box(msg) }), rest: Finished }
	}

## A wait over, as the message it was given.
timer_due_for_host! : Held, Box(TimerWork) => Turn
timer_due_for_host! = |held, work| heard!(held, Box.unbox(Box.unbox(work).msg))

## A request's answer, as the message its job named.
http_answered_for_host! : Held, Box(HttpWork), Try(Http.Response, Http.Failure) => Turn
http_answered_for_host! = |held, work, answer| heard!(held, (Box.unbox(work).done)(answer))

## Something a service of the app's own said, as the message its listening makes of it. The box goes
## back, for the next.
native_said_for_host! : Held, Box(ListenWork), Str => Listened
native_said_for_host! = |held, work, words| { turn: heard!(held, (Box.unbox(work).said)(words)), work }

## A listening ended, as the message it makes of that.
native_ended_for_host! : Held, Box(ListenWork), Native.Ending => Turn
native_ended_for_host! = |held, work, ending| heard!(held, (Box.unbox(work).ended)(ending))

## What background work said, as the message it made.
background_heard_for_host! : Held, Box(BackgroundAnswer) => Turn
background_heard_for_host! = |held, answer| heard!(held, Box.unbox(Box.unbox(answer).msg))

## The person came back to the app, heard as the message `program.foreground` names; ignored by an
## app that names none.
returned_for_host! : Held => EventStep
returned_for_host! = |held|
	match program.foreground {
		Ignored => Ignored({ held: held })
		Heard(msg) => Turned(heard!(held, msg))
	}

## A file opened into the app, heard as the message `program.opening` makes; ignored, as a tap no
## node hears is, by an app that takes no files. `RocApp` refuses such a file before reading it,
## and its launch check keeps iOS from opening one into the app, but another host may hand one.
file_opened_for_host! : Held, FileImport.Opened => EventStep
file_opened_for_host! = |held, opened|
	match program.opening {
		Closed => Ignored({ held: held })
		Takes(taking) => Turned(heard!(held, FileImport.Taking.heard(taking, opened)))
	}

## The types of file the app takes when one is opened into it, for the host to check the app's
## Info.plist for at launch: none for an app that takes none.
opening_for_host : () -> List(Str)
opening_for_host = ||
	match program.opening {
		Closed => []
		Takes(taking) => FileImport.Taking.types(taking)
	}

## A question about access still in flight when the app goes: its box moves in and Roc frees
## it on return, the app's continuation with it. Only Roc can free a box.
contacts_access_drop_for_host : Box(AccessWork) -> {}
contacts_access_drop_for_host = |_work| {}

## A read still in flight when the app goes.
contacts_read_drop_for_host : Box(ReadWork) -> {}
contacts_read_drop_for_host = |_work| {}

## A file asked for still in flight when the app goes (the picker still up).
file_imported_drop_for_host : Box(ImportWork) -> {}
file_imported_drop_for_host = |_work| {}

## A load still in flight when the app goes.
storage_loaded_drop_for_host : Box(LoadWork) -> {}
storage_loaded_drop_for_host = |_work| {}

## A save still in flight when the app goes: the host finishes it, and no one hears.
storage_saved_drop_for_host : Box(SaveWork) -> {}
storage_saved_drop_for_host = |_work| {}

## Today asked for, still in flight when the app goes.
dates_today_drop_for_host : Box(TodayWork) -> {}
dates_today_drop_for_host = |_work| {}

## A question about notifications still in flight when the app goes.
notifications_access_drop_for_host : Box(AllowedWork) -> {}
notifications_access_drop_for_host = |_work| {}

## A set still being scheduled when the app goes: the host finishes it, and no one hears.
notifications_scheduled_drop_for_host : Box(ScheduleWork) -> {}
notifications_scheduled_drop_for_host = |_work| {}

## A wait stopped, or not over when the app goes.
timer_due_drop_for_host : Box(TimerWork) -> {}
timer_due_drop_for_host = |_work| {}

## A request stopped, or still out when the app goes.
http_answered_drop_for_host : Box(HttpWork) -> {}
http_answered_drop_for_host = |_work| {}

## A listening stopped, or still going when the app goes.
native_drop_for_host : Box(ListenWork) -> {}
native_drop_for_host = |_work| {}

## Background work stopped, or not begun when the app goes.
background_run_drop_for_host : Box(BackgroundWork) -> {}
background_run_drop_for_host = |_work| {}

## What background work said once it was stopped, or its app gone.
background_heard_drop_for_host : Box(BackgroundAnswer) -> {}
background_heard_drop_for_host = |_answer| {}

# readme: drop
## The model, when the app goes: the box moves in and Roc frees it on return; the body has
## nothing more to do.
drop_for_host : Held -> {}
drop_for_host = |_held| {}

# readme: end

## Tests only: the app's first view, for the C diff to mount.
view_fixture_for_host : () -> ViewFixture
view_fixture_for_host = || {
	(model, _effects) = (program.init)()
	view = View.whole((program.view)(model))
	{ view, mount: View.mount(view) }
}

## Tests only: the fixture, given back. It moves in and Roc frees it on return, its handlers'
## boxes with it; the body has nothing more to do.
view_fixture_drop_for_host : ViewFixture -> {}
view_fixture_drop_for_host = |_fixture| {}
