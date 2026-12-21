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
import Notifications
import Service
import Storage

FakeHost := [].{

	## An answer a test gives the fake host, for every effect of its kind: access (to a check or
	## a prompt), a read, a picked file's outcome, a load, a save, today, access to
	## notifications, what came of scheduling them. A test gives only the kinds its app asks for; a
	## second of a kind stops the test, naming the kind.
	Answer := [Status(AddressBook.Status), Fetched(AddressBook.Fetched), Imported(FileImport.Outcome), Loaded(Storage.Loaded), Saved(Storage.Saved), Date(Dates.Date), NotificationStatus(Notifications.Status), NotificationOutcome(Notifications.Outcome)]

	## Tests and the platform only (`platform/scripts/leave-unforged.sh`): the messages a host
	## would send back for `effect`, answering every question as `answers` say: one for a
	## question, none for an effect with no answer. Each answer is made from the effect it answers,
	## so none can be for another. It takes the app's `program`, and stops, as the platform does, on
	## an effect of a service its `services` do not declare: a test cannot hand it another list. It
	## stops too, naming the kind, when the app asks a question `answers` has no answer for.
	answered : Effect(msg), { services : List(Service), ..others }, List(FakeHost.Answer) -> List(msg)
	answered = |effect, program, answers| {
		Service.declared(Effect.service(effect), program.services)
		match effect {
			CheckContacts(done) => [done(AddressBook.access_of(FakeHost.status_in(answers)))]
			AskContacts({ done, .. }) => [done(AddressBook.access_of(FakeHost.status_in(answers)))]
			ReadContacts({ done, .. }) => [done(AddressBook.read_of(FakeHost.fetched_in(answers)))]
			OpenSettings => []
			ImportFile(done) => [done(FakeHost.imported_in(answers))]
			Load({ done, .. }) => [done(FakeHost.loaded_in(answers))]
			Save({ done, .. }) => [done(FakeHost.saved_in(answers))]
			Today(done) => [done(FakeHost.date_in(answers))]
			CheckNotifications(done) => [done(Notifications.allowed_of(FakeHost.notification_status_in(answers)))]
			AskNotifications({ done, .. }) => [done(Notifications.allowed_of(FakeHost.notification_status_in(answers)))]
			ScheduleNotifications({ done, .. }) => [done(Notifications.scheduled_of(FakeHost.notification_outcome_in(answers)))]
		}
	}

	## Tests and the platform only (`platform/scripts/leave-unforged.sh`): the model once every
	## effect of `turn` is answered as `answers` say, each answer's turn taken with `update` in
	## order, and theirs, until none asks more. An app's tests hand it their `init()` or one
	## `update`, and the app's `program` (its `update`, and its `services`, which `answered` checks).
	settled : (model, List(Effect(msg))), { update : model, msg -> (model, List(Effect(msg))), services : List(Service), ..others }, List(FakeHost.Answer) -> model
	settled = |(model, effects), program, answers|
		effects.fold(
			model,
			|so_far, effect|
				FakeHost.answered(effect, program, answers).fold(so_far, |before, msg| FakeHost.settled((program.update)(before, msg), program, answers)),
		)

	## Tests and the platform only (`platform/scripts/leave-unforged.sh`): the access `answers`
	## give, for a check or a prompt.
	status_in : List(FakeHost.Answer) -> AddressBook.Status
	status_in = |answers|
		match answers.keep_oks(
			|answer| match answer {
				Status(status) => Ok(status)
				_ => Err(OtherKind)
			},
		) {
			[status] => status
			[] => crash "the app asks about access, and the test gives the fake host no Status answer"
			_ => crash "the test gives the fake host more than one Status answer: give one"
		}

	## Tests and the platform only (`platform/scripts/leave-unforged.sh`): the read `answers` give.
	fetched_in : List(FakeHost.Answer) -> AddressBook.Fetched
	fetched_in = |answers|
		match answers.keep_oks(
			|answer| match answer {
				Fetched(fetched) => Ok(fetched)
				_ => Err(OtherKind)
			},
		) {
			[fetched] => fetched
			[] => crash "the app reads the contacts, and the test gives the fake host no Fetched answer"
			_ => crash "the test gives the fake host more than one Fetched answer: give one"
		}

	## Tests and the platform only (`platform/scripts/leave-unforged.sh`): the picked file's
	## outcome `answers` give.
	imported_in : List(FakeHost.Answer) -> FileImport.Outcome
	imported_in = |answers|
		match answers.keep_oks(
			|answer| match answer {
				Imported(outcome) => Ok(outcome)
				_ => Err(OtherKind)
			},
		) {
			[outcome] => outcome
			[] => crash "the app imports a file, and the test gives the fake host no Imported answer"
			_ => crash "the test gives the fake host more than one Imported answer: give one"
		}

	## Tests and the platform only (`platform/scripts/leave-unforged.sh`): the load `answers` give.
	loaded_in : List(FakeHost.Answer) -> Storage.Loaded
	loaded_in = |answers|
		match answers.keep_oks(
			|answer| match answer {
				Loaded(loaded) => Ok(loaded)
				_ => Err(OtherKind)
			},
		) {
			[loaded] => loaded
			[] => crash "the app loads what it saved, and the test gives the fake host no Loaded answer"
			_ => crash "the test gives the fake host more than one Loaded answer: give one"
		}

	## Tests and the platform only (`platform/scripts/leave-unforged.sh`): the save's outcome
	## `answers` give.
	saved_in : List(FakeHost.Answer) -> Storage.Saved
	saved_in = |answers|
		match answers.keep_oks(
			|answer| match answer {
				Saved(saved) => Ok(saved)
				_ => Err(OtherKind)
			},
		) {
			[saved] => saved
			[] => crash "the app saves, and the test gives the fake host no Saved answer"
			_ => crash "the test gives the fake host more than one Saved answer: give one"
		}

	## Tests and the platform only (`platform/scripts/leave-unforged.sh`): today, as `answers` give it.
	date_in : List(FakeHost.Answer) -> Dates.Date
	date_in = |answers|
		match answers.keep_oks(
			|answer| match answer {
				Date(date) => Ok(date)
				_ => Err(OtherKind)
			},
		) {
			[date] => date
			[] => crash "the app asks today's date, and the test gives the fake host no Date answer"
			_ => crash "the test gives the fake host more than one Date answer: give one"
		}

	## Tests and the platform only (`platform/scripts/leave-unforged.sh`): access to
	## notifications, as `answers` give it, for a check or a prompt.
	notification_status_in : List(FakeHost.Answer) -> Notifications.Status
	notification_status_in = |answers|
		match answers.keep_oks(
			|answer| match answer {
				NotificationStatus(status) => Ok(status)
				_ => Err(OtherKind)
			},
		) {
			[status] => status
			[] => crash "the app asks about notifications, and the test gives the fake host no NotificationStatus answer"
			_ => crash "the test gives the fake host more than one NotificationStatus answer: give one"
		}

	## Tests and the platform only (`platform/scripts/leave-unforged.sh`): what came of
	## scheduling, as `answers` give it.
	notification_outcome_in : List(FakeHost.Answer) -> Notifications.Outcome
	notification_outcome_in = |answers|
		match answers.keep_oks(
			|answer| match answer {
				NotificationOutcome(outcome) => Ok(outcome)
				_ => Err(OtherKind)
			},
		) {
			[outcome] => outcome
			[] => crash "the app schedules notifications, and the test gives the fake host no NotificationOutcome answer"
			_ => crash "the test gives the fake host more than one NotificationOutcome answer: give one"
		}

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
