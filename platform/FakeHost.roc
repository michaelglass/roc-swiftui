## A host in Roc for an app's tests: it answers each effect as the test says (`Answer`: access, a
## read in the host's words, a file's outcome, a load, a save, today, notifications; a test gives only the answers its app asks for), so an
## app's update can be driven through its effects with no Swift. It makes the permission only a host's answer gives (an `Asker`, a `Reader`, a `Scheduler`), so it is the
## platform's and the tests' only: a type with no values, so nothing can call it as a method, and
## `platform/scripts/leave-unforged.sh` keeps app code outside an `expect` from naming it.
import AddressBook
import Dates
import Effect
import FileImport
import Http
import Job
import Native
import Notifications
import Storage
import Subscription

FakeHost := [].{

	## An answer a test gives the fake host, for every effect of its kind: access (to a check or
	## a prompt), a read, a picked file's outcome, a load, a save, today, access to
	## notifications, what came of scheduling them. A test gives only the kinds its app asks for; a
	## second of a kind stops the test, naming the kind.
	Answer := [Status(AddressBook.Status), Fetched(AddressBook.Fetched), Imported(FileImport.Outcome), Loaded(Storage.Loaded), Saved(Storage.Saved), Date(Dates.Date), NotificationStatus(Notifications.Status), NotificationOutcome(Notifications.Outcome), Responded(Try(Http.Response, Http.Failure))]

	## Tests and the platform only (`platform/scripts/leave-unforged.sh`): the messages a host
	## would send back for `effect`, answering every question as `answers` say: one for a
	## question, none for an effect with no answer. A wait is over at once, and
	## background work is Roc, so it is done here, every step heard: neither needs an answer from the test.
	## Each answer is made from the effect it answers,
	## so none can be for another. It stops, naming the kind, when the app asks a question `answers` has
	## no answer for.
	answered : Effect(msg), { websites : Http.Websites, ..others }, List(FakeHost.Answer) -> List(msg)
	answered = |effect, program, answers|
		match Effect.asked(effect) {
			CheckContacts({ done }) => [done(AddressBook.access_of(status_in(answers)))]
			AskContacts({ done }) => [done(AddressBook.access_of(status_in(answers)))]
			ReadContacts({ done }) => [done(AddressBook.read_of(fetched_in(answers)))]
			OpenSettings => []
			ImportFile({ done }) => [done(imported_in(answers))]
			Load({ done, .. }) => [done(loaded_in(answers))]
			Save({ done, .. }) => [done(saved_in(answers))]
			Today({ done }) => [done(date_in(answers))]
			CheckNotifications({ done }) => [done(Notifications.allowed_of(notification_status_in(answers)))]
			AskNotifications({ done }) => [done(Notifications.allowed_of(notification_status_in(answers)))]
			ScheduleNotifications({ done, .. }) => [done(Notifications.scheduled_of(notification_outcome_in(answers)))]
			Start({ job, .. }) =>
				match Job.asked(job) {
					After({ msg, .. }) => [msg]
					Fetch({ request, done }) => [done(if (program.websites.cover(request.url)) responded_in(answers) else Err(NotListed(request.url)))]
					Work(work) => said_by(work, [])
				}
			Stop(_) | Move(_) | Tell(_) => []
		}

	## Tests and the platform only (`platform/scripts/leave-unforged.sh`): the model once every
	## effect of `turn` is answered as `answers` say, each answer's turn taken with `update` in
	## order, and theirs, until none asks more. An app's tests hand it their `init()` or one
	## `update`, and the app's `program`.
	## An app whose wait starts another for ever never settles: test it one `answered` at a time.
	settled : (model, List(Effect(msg))), { update : model, msg -> (model, List(Effect(msg))), websites : Http.Websites, ..others }, List(FakeHost.Answer) -> model
	settled = |(model, effects), program, answers|
		not_replaced(effects).fold(
			model,
			|so_far, effect|
				FakeHost.answered(effect, program, answers).fold(so_far, |before, msg| FakeHost.settled((program.update)(before, msg), program, answers)),
		)

	## An app whose answers are held back: its model, and what it has asked and not heard, oldest first.
	Slow(model, msg) :: { model : model, waiting : List(Effect(msg)) }.{

		## The model as it stands.
		model : FakeHost.Slow(model, msg) -> model
		model = |slow| slow.model
	}

	## Tests and the platform only (`platform/scripts/leave-unforged.sh`): the app from `turn` on, for
	## `UiTest.run_slowly`: each question waits until a step has its answer `Arrive`, made as `answers` say. A
	## job replaced or stopped waits no more, as on a phone. A wait (`Job.after`) is over when it arrives.
	slowly : (model, List(Effect(msg))), { update : model, msg -> (model, List(Effect(msg))), view : model -> view, websites : Http.Websites, ..others }, List(FakeHost.Answer) -> { model : FakeHost.Slow(model, msg), view : FakeHost.Slow(model, msg) -> view, hear : FakeHost.Slow(model, msg), msg -> FakeHost.Slow(model, msg), arrive : FakeHost.Slow(model, msg), [First, Last] -> Try(FakeHost.Slow(model, msg), Str) }
	slowly = |(first, asked), program, answers| {
		hears = |slow, msg| {
			(next, more) = (program.update)(slow.model, msg)
			{ model: next, waiting: waiting_after(slow.waiting, more) }
		}
		{
			model: { model: first, waiting: waiting_after([], asked) },
			view: |slow| (program.view)(slow.model),
			hear: hears,
			arrive: |slow, which| {
				(found, rest) =
					match which {
						First => (slow.waiting.first(), slow.waiting.drop_first(1))
						Last => (slow.waiting.last(), slow.waiting.drop_last(1))
					}
				match found {
					Ok(effect) => Ok(FakeHost.answered(effect, program, answers).fold({ model: slow.model, waiting: rest }, hears))
					Err(_) => Err("the app waits for no answer")
				}
			},
		}
	}

	## Something that happens for a subscription to hear: `FakeHost.returned`, `FakeHost.passed`,
	## `FakeHost.said` or `FakeHost.ended`.
	Event :: [CameBack, Passed(U64), Said({ to : Str, words : Str }), Ended({ to : Str, ending : Native.Ending })]

	## The person comes back to the app.
	returned : FakeHost.Event
	returned = CameBack

	## The time of each `Subscription.every(wait, …)` passes once.
	passed : Job.Wait -> FakeHost.Event
	passed = |wait| Passed(Job.milliseconds(wait))

	## `service` says `words`, whatever it was asked for, as its Swift writes them: its `read` parses them as on a phone.
	said : Native.Listening(asked, said), Str -> FakeHost.Event
	said = |service, words| Said({ to: Native.Listening.name(service), words })

	## `service` ends.
	ended : Native.Listening(asked, said), Native.Ending -> FakeHost.Event
	ended = |service, ending| Ended({ to: Native.Listening.name(service), ending })

	## Tests and the platform only (`platform/scripts/leave-unforged.sh`): `model` after `events`, one after
	## another, each heard by what the model then subscribes to and every effect of it answered as `answers`
	## say (`FakeHost.settled`). An event the model does not subscribe to changes nothing, as on a phone.
	after : model, { update : model, msg -> (model, List(Effect(msg))), subscriptions : model -> List(Subscription(msg)), websites : Http.Websites, ..others }, List(FakeHost.Event), List(FakeHost.Answer) -> model
	after = |model, program, events, answers|
		events.fold(
			model,
			|so_far, event|
				happening(event, FakeHost.kept_going(so_far, program)).fold(
					so_far,
					|now, happened|
						Subscription.heard((program.subscriptions)(now), happened).fold(now, |before, msg| FakeHost.settled((program.update)(before, msg), program, answers)),
				),
		)

	## Tests and the platform only (`platform/scripts/leave-unforged.sh`): what the host keeps going for
	## `model`: clocks, by their milliseconds, and services, by name and what each is asked for.
	kept_going : model, { subscriptions : model -> List(Subscription(msg)), ..others } -> List(Subscription.Source)
	kept_going = |model, program| Subscription.kept_going((program.subscriptions)(model))

	## Tests and the platform only (`platform/scripts/leave-unforged.sh`): the messages a host
	## would send for a file opened into the app, as `program.opening` hears it: one for an app
	## that takes files, none for one that is `Closed`. A test folds them through its `update`.
	opened : { opening : FileImport.Opening(msg), ..others }, FileImport.Opened -> List(msg)
	opened = |program, file|
		match program.opening {
			Closed => []
			Takes(taking) => [FileImport.Taking.heard(taking, file)]
		}

	## What an effect does to a named job or to a service of the app's own.
	Did := [Started(Str), Stopped(Str), Told({ service : Str, words : Str }), SomethingElse].{
		is_eq : _
	}

	## Tests and the platform only (`platform/scripts/leave-unforged.sh`): the name of the job `effect`
	## starts (`Effect.latest`) or stops, or what it tells a service, as its Swift reads it; for a test of
	## what an update sets going.
	did : Effect(msg) -> FakeHost.Did
	did = |effect|
		match Effect.asked(effect) {
			Start({ place: Latest(name), .. }) => Started(name)
			Stop(name) => Stopped(name)
			Tell({ to, words }) => Told({ service: to, words })
			_ => SomethingElse
		}
}

## What `event` is to a host that keeps `going` going: a service says a thing once for each thing it is asked for.
happening : FakeHost.Event, List(Subscription.Source) -> List(Subscription.Happened)
happening = |event, going| {
	asked_of = |service| going.keep_oks(
		|source| match source {
			Service({ to, asking }) if to == service => Ok(asking)
			_ => Err(Another)
		},
	)
	match event {
		CameBack => [CameBack]
		Passed(time) => [Passed(time)]
		Said({ to, words }) => asked_of(to).map(|asking| Said({ to, asking, words }))
		Ended({ to, ending }) => asked_of(to).map(|asking| Ended({ to, asking, ending }))
	}
}

## What waits for an answer once `more` is asked: a job of `waiting` that one of them replaces or stops waits
## no more, and an effect with no answer never does.
waiting_after : List(Effect(msg)), List(Effect(msg)) -> List(Effect(msg))
waiting_after = |waiting, more| not_replaced(waiting.concat(more)).keep_if(is_answered)

is_answered : Effect(msg) -> Bool
is_answered = |effect|
	match Effect.asked(effect) {
		OpenSettings | Stop(_) | Move(_) | Tell(_) => Bool.False
		_ => Bool.True
	}

## The effects but for the jobs a later one of the same turn replaces or stops.
not_replaced : List(Effect(msg)) -> List(Effect(msg))
not_replaced = |effects|
	match effects {
		[] => []
		[first, .. as rest] => {
			kept = not_replaced(rest)
			match Effect.asked(first) {
				Start({ place: Latest(name), .. }) if rest.any(|later| ends(later, name)) => kept
				_ => [first].concat(kept)
			}
		}
	}

ends : Effect(msg), Str -> Bool
ends = |effect, name|
	match Effect.asked(effect) {
		Start({ place: Latest(other), .. }) | Stop(other) => other == name
		_ => Bool.False
	}

said_by : (() -> Job.Step(msg)), List(msg) -> List(msg)
said_by = |work, heard|
	match work() {
		More({ said, rest }) => said_by(rest, heard.append(said))
		Last(msg) => heard.append(msg)
	}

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
