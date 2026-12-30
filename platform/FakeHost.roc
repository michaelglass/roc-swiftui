## A host in Roc for an app's tests: it answers each effect as the test says (`Answer`: access, a
## read in the host's words, a file's outcome, a load, a save, today, notifications; a test gives only the answers its app asks for), so an
## app's update can be driven through its effects with no Swift. It makes the permission only a host's answer gives (an `Asker`, a `Reader`, a `Scheduler`), so it is the
## platform's and the tests' only: a type with no values, so nothing can call it as a method, and
## `platform/scripts/leave-unforged.sh` keeps app code outside an `expect` from naming it.
import AddressBook
import Dates
import Effect
import FileImport
import Foreground
import Http
import Job
import Native
import Notifications
import Service
import Storage

FakeHost := [].{

	## An answer a test gives the fake host, for every effect of its kind: access (to a check or
	## a prompt), a read, a picked file's outcome, a load, a save, today, access to
	## notifications, what came of scheduling them. A test gives only the kinds its app asks for; a
	## second of a kind stops the test, naming the kind.
	Answer := [Status(AddressBook.Status), Fetched(AddressBook.Fetched), Imported(FileImport.Outcome), Loaded(Storage.Loaded), Saved(Storage.Saved), Date(Dates.Date), NotificationStatus(Notifications.Status), NotificationOutcome(Notifications.Outcome), Responded(Try(Http.Response, Http.Failure)), Native({ service : Str, says : List(Native.Heard) })]

	## Tests and the platform only (`platform/scripts/leave-unforged.sh`): the messages a host
	## would send back for `effect`, answering every question as `answers` say: one for a
	## question, none for an effect with no answer. A wait is over at once, and
	## background work is Roc, so it is done here, every step heard: neither needs an answer from the test.
	## A listening hears all its answer says at once (`Native`, one for each service). Each answer is made from the effect it answers,
	## so none can be for another. It takes the app's `program`, and stops, as the platform does, on
	## an effect of a service its `services` do not declare: a test cannot hand it another list. It
	## stops too, naming the kind, when the app asks a question `answers` has no answer for.
	answered : Effect(msg), { services : List(Service), ..others }, List(FakeHost.Answer) -> List(msg)
	answered = |effect, program, answers| {
		Service.declared(Effect.service(effect), program.services)
		match effect {
			CheckContacts(done) => [done(AddressBook.access_of(status_in(answers)))]
			AskContacts({ done, .. }) => [done(AddressBook.access_of(status_in(answers)))]
			ReadContacts({ done, .. }) => [done(AddressBook.read_of(fetched_in(answers)))]
			OpenSettings => []
			ImportFile(done) => [done(imported_in(answers))]
			Load({ done, .. }) => [done(loaded_in(answers))]
			Save({ done, .. }) => [done(saved_in(answers))]
			Today(done) => [done(date_in(answers))]
			CheckNotifications(done) => [done(Notifications.allowed_of(notification_status_in(answers)))]
			AskNotifications({ done, .. }) => [done(Notifications.allowed_of(notification_status_in(answers)))]
			ScheduleNotifications({ done, .. }) => [done(Notifications.scheduled_of(notification_outcome_in(answers)))]
			Start({ job: After({ msg, .. }), .. }) => [msg]
			Start({ job: Fetch({ done, .. }), .. }) => [done(responded_in(answers))]
			Start({ job: Work(work), .. }) => said_by(work, [])
			Start({ job: Listen({ to, heard, .. }), .. }) => said_in(answers, to).map(heard)
			Stop(_) | Move(_) | Tell(_) => []
		}
	}

	## Tests and the platform only (`platform/scripts/leave-unforged.sh`): the model once every
	## effect of `turn` is answered as `answers` say, each answer's turn taken with `update` in
	## order, and theirs, until none asks more. An app's tests hand it their `init()` or one
	## `update`, and the app's `program` (its `update`, and its `services`, which `answered` checks).
	## An app whose wait starts another for ever never settles: test it one `answered` at a time.
	settled : (model, List(Effect(msg))), { update : model, msg -> (model, List(Effect(msg))), services : List(Service), ..others }, List(FakeHost.Answer) -> model
	settled = |(model, effects), program, answers|
		not_replaced(effects).fold(
			model,
			|so_far, effect|
				FakeHost.answered(effect, program, answers).fold(so_far, |before, msg| FakeHost.settled((program.update)(before, msg), program, answers)),
		)

	## Tests and the platform only (`platform/scripts/leave-unforged.sh`): the messages a host
	## would send when the person comes back to the app: one if `program.foreground` hears it.
	returned : { foreground : Foreground(msg), ..others } -> List(msg)
	returned = |program|
		match program.foreground {
			Ignored => []
			Heard(msg) => [msg]
		}

	## Tests and the platform only (`platform/scripts/leave-unforged.sh`): the messages a host
	## would send for a file opened into the app, as `program.opening` hears it: one for an app
	## that takes files, none for one that is `Closed`. A test folds them through its `update`.
	opened : { opening : FileImport.Opening(msg), ..others }, FileImport.Opened -> List(msg)
	opened = |program, file|
		match program.opening {
			Closed => []
			Takes({ opened: heard_as, .. }) => [heard_as(file)]
		}
}

## The effects but for the jobs a later one of the same turn replaces or stops.
not_replaced : List(Effect(msg)) -> List(Effect(msg))
not_replaced = |effects|
	match effects {
		[] => []
		[first, .. as rest] => {
			kept = not_replaced(rest)
			match first {
				Start({ place: Latest(name), .. }) if rest.any(|later| ends(later, name)) => kept
				_ => [first].concat(kept)
			}
		}
	}

ends : Effect(msg), Str -> Bool
ends = |effect, name|
	match effect {
		Start({ place: Latest(other), .. }) | Stop(other) => other == name
		_ => Bool.False
	}

said_by : (() -> Job.Step(msg)), List(msg) -> List(msg)
said_by = |work, heard|
	match work() {
		More({ said, rest }) => said_by(rest, heard.append(said))
		Last(msg) => heard.append(msg)
	}

## What the service `name` says to a listening.
said_in : List(FakeHost.Answer), Str -> List(Native.Heard)
said_in = |answers, name|
	only(
		answers.keep_oks(
			|answer| match answer {
				Native({ service, says }) if service == name => Ok(says)
				_ => Err(OtherKind)
			},
		),
		{ kind: "Native(${name})", question: "the app listens to its service ${name}" },
	)

responded_in : List(FakeHost.Answer) -> Try(Http.Response, Http.Failure)
responded_in = |answers|
	only(
		answers.keep_oks(
			|answer| match answer {
				Responded(response) => Ok(response)
				_ => Err(OtherKind)
			},
		),
		{ kind: "Responded", question: "the app sends a request" },
	)

status_in : List(FakeHost.Answer) -> AddressBook.Status
status_in = |answers|
	only(
		answers.keep_oks(
			|answer| match answer {
				Status(status) => Ok(status)
				_ => Err(OtherKind)
			},
		),
		{ kind: "Status", question: "the app asks about access" },
	)

fetched_in : List(FakeHost.Answer) -> AddressBook.Fetched
fetched_in = |answers|
	only(
		answers.keep_oks(
			|answer| match answer {
				Fetched(fetched) => Ok(fetched)
				_ => Err(OtherKind)
			},
		),
		{ kind: "Fetched", question: "the app reads the contacts" },
	)

imported_in : List(FakeHost.Answer) -> FileImport.Outcome
imported_in = |answers|
	only(
		answers.keep_oks(
			|answer| match answer {
				Imported(outcome) => Ok(outcome)
				_ => Err(OtherKind)
			},
		),
		{ kind: "Imported", question: "the app imports a file" },
	)

loaded_in : List(FakeHost.Answer) -> Storage.Loaded
loaded_in = |answers|
	only(
		answers.keep_oks(
			|answer| match answer {
				Loaded(loaded) => Ok(loaded)
				_ => Err(OtherKind)
			},
		),
		{ kind: "Loaded", question: "the app loads what it saved" },
	)

saved_in : List(FakeHost.Answer) -> Storage.Saved
saved_in = |answers|
	only(
		answers.keep_oks(
			|answer| match answer {
				Saved(saved) => Ok(saved)
				_ => Err(OtherKind)
			},
		),
		{ kind: "Saved", question: "the app saves" },
	)

date_in : List(FakeHost.Answer) -> Dates.Date
date_in = |answers|
	only(
		answers.keep_oks(
			|answer| match answer {
				Date(date) => Ok(date)
				_ => Err(OtherKind)
			},
		),
		{ kind: "Date", question: "the app asks today's date" },
	)

notification_status_in : List(FakeHost.Answer) -> Notifications.Status
notification_status_in = |answers|
	only(
		answers.keep_oks(
			|answer| match answer {
				NotificationStatus(status) => Ok(status)
				_ => Err(OtherKind)
			},
		),
		{ kind: "NotificationStatus", question: "the app asks about notifications" },
	)

notification_outcome_in : List(FakeHost.Answer) -> Notifications.Outcome
notification_outcome_in = |answers|
	only(
		answers.keep_oks(
			|answer| match answer {
				NotificationOutcome(outcome) => Ok(outcome)
				_ => Err(OtherKind)
			},
		),
		{ kind: "NotificationOutcome", question: "the app schedules notifications" },
	)

## The one answer of its kind a test gave; stops, naming the kind, when there is none for the
## app's question, or more than one.
only : List(answer), { kind : Str, question : Str } -> answer
only = |found, { kind, question }|
	match found {
		[answer] => answer
		[] => crash "${question}, and the test gives the fake host no ${kind} answer"
		_ => crash "the test gives the fake host more than one ${kind} answer: give one"
	}
