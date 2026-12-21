## Cards to post, and a notification for each on its day, scheduled anew each time the app is
## opened. The example of the platform's notifications, and their tests' fixture.
app [program] { pf: platform "../../main.roc", tree: "../../../packages/tree/roc/main.roc" }

import pf.AddressBook
import pf.Dates
import pf.Effect
import pf.FakeHost
import pf.FileImport
import pf.Foreground
import pf.Notifications
import pf.Service
import tree.Tree

## The cards, and how their reminders stand.
Model : { cards : List(Notifications.Notification), reminders : Reminders }

## `On` holds the scheduler, so only an app that may schedule can.
Reminders : [Checking, NotAsked(Notifications.Asker), Asking, Off, On({ scheduler : Notifications.Scheduler, last : Last })]

## What came of the last set scheduled.
Last : [Scheduling, Scheduled(Notifications.Scheduled), Failed(Str)]

Msg : [
	Returned,
	Allow(Notifications.Asker),
	Answered(Notifications.Access),
	Came(Try(Notifications.Scheduled, Notifications.Unscheduled)),
	Typed(Str),
]

program = { init, update, view, services, opening, foreground }

services : List(Service)
services = [Notifications]

## The app takes no file opened into it.
opening : FileImport.Opening(Msg)
opening = Closed

# readme: reminders
## The person may have turned notifications on or off while away.
foreground : Foreground(Msg)
foreground = Heard(Returned)

init : () -> (Model, List(Effect(Msg)))
init = || ({ cards: [ada, ben], reminders: Checking }, [Effect.check_notifications(|access| Answered(access))])

update : Model, Msg -> (Model, List(Effect(Msg)))
update = |model, msg|
	match msg {
		Returned => (model, [Effect.check_notifications(|access| Answered(access))])
		Allow(asker) => ({ ..model, reminders: Asking }, [Effect.ask_notifications(asker, |access| Answered(access))])
		Answered(NotAsked(asker)) => ({ ..model, reminders: NotAsked(asker) }, [])
		Answered(Denied) => ({ ..model, reminders: Off }, [])
		Answered(Allowed(scheduler)) => scheduling(model, scheduler)
		Came(came) => (came_of(model, came), [])
		Typed(words) => typed(model, words)
	}

## Every card's reminder, in place of the ones before.
scheduling : Model, Notifications.Scheduler -> (Model, List(Effect(Msg)))
scheduling = |model, scheduler| (
	{ ..model, reminders: On({ scheduler, last: Scheduling }) },
	[Effect.schedule_notifications(scheduler, model.cards, |came| Came(came))],
)

# readme: end

came_of : Model, Try(Notifications.Scheduled, Notifications.Unscheduled) -> Model
came_of = |model, came|
	match (model.reminders, came) {
		(On({ scheduler, .. }), Ok(scheduled)) => { ..model, reminders: On({ scheduler, last: Scheduled(scheduled) }) }
		(On({ scheduler, .. }), Err(Failed(why))) => { ..model, reminders: On({ scheduler, last: Failed(why) }) }
		(On(_), Err(NotAllowed(NotAsked(asker)))) => { ..model, reminders: NotAsked(asker) }
		(On(_), Err(NotAllowed(Denied))) => { ..model, reminders: Off }
		_ => model
	}

## A card for each time typed ("2026-12-31 09:00", a line each), in place of the ones before; words
## that are no time change nothing.
typed : Model, Str -> (Model, List(Effect(Msg)))
typed = |model, words|
	match model.reminders {
		On({ scheduler, .. }) => {
			times = words.split_on("\n").map(time_of).keep_oks(|time| time)
			if (times.is_empty()) (model, []) else scheduling({ ..model, cards: times.map(|{ date, time }| { title: "Post a card", body: "Due at ${two(time.hour())}:${two(time.minute())}", date, time }) }, scheduler)
		}
		_ => (model, [])
	}

## The date and time in "2026-12-31 09:00".
time_of : Str -> Try({ date : Dates.Date, time : Dates.Time }, [NoTime])
time_of = |words|
	match words.split_on(" ").map(|part| part.split_on(if (part.contains(":")) ":" else "-")) {
		[[year, month, day], [hour, minute]] =>
			match (U16.from_str(year), I64.from_str(month), U8.from_str(day), U8.from_str(hour), U8.from_str(minute)) {
				(Ok(in_year), Ok(in_month), Ok(on_day), Ok(at_hour), Ok(at_minute)) => time_at(in_year, in_month, on_day, at_hour, at_minute)
				_ => Err(NoTime)
			}
		_ => Err(NoTime)
	}

time_at : U16, I64, U8, U8, U8 -> Try({ date : Dates.Date, time : Dates.Time }, [NoTime])
time_at = |year, month, day, hour, minute|
	match (AddressBook.Month.from_i64(month), Dates.Time.of(hour, minute)) {
		(Ok(in_month), Ok(time)) =>
			match Dates.Date.of(year, in_month, day) {
				Ok(date) => Ok({ date, time })
				Err(_) => Err(NoTime)
			}
		_ => Err(NoTime)
	}

two : U8 -> Str
two = |number| if (number < 10) "0${number.to_str()}" else number.to_str()

ada : Notifications.Notification
ada = { title: "Post Ada's card", body: "Her birthday is on Friday", date: real(2027, January, 5), time: nine }

ben : Notifications.Notification
ben = { title: "Post Ben's card", body: "His birthday is on Monday", date: real(2026, December, 1), time: nine }

nine : Dates.Time
nine = Dates.Time.of(9, 0) ?? crash "reminders: nine is a time"

real : U16, AddressBook.Month, U8 -> Dates.Date
real = |year, month, day| Dates.Date.of(year, month, day) ?? crash "reminders: the cards' dates are real"

view : Model -> Tree.Node(Msg)
view = |model|
	Tree.element(
		"ui-vstack",
		[],
		match model.reminders {
			Checking => [line("Checking")]
			NotAsked(asker) => [line("Not asked"), Tree.hearing("ui-button", [], [Tree.tap("action", Allow(asker))], [Text("Remind me")])]
			Asking => [line("Asking")]
			Off => [line("Notifications are off")]
			On({ last, .. }) => [line(last_words(last)), Tree.hearing("ui-text-area", [], [Tree.typed("text", |words| Typed(words))], [])]
		},
	)

last_words : Last -> Str
last_words = |last|
	match last {
		Scheduling => "Scheduling"
		Scheduled({ waiting, past, beyond }) => "${waiting.to_str()} waiting, ${past.to_str()} past, ${beyond.to_str()} beyond"
		Failed(why) => "Failed: ${why}"
	}

line : Str -> Tree.Node(Msg)
line = |words| Tree.element("ui-text", [], [Text(words)])

## The words on the screen's first line.
says : Model -> Str
says = |model|
	match view(model) {
		Element({ kids: [Element({ kids: [Text(words)], .. }), ..], .. }) => words
		_ => crash "reminders: the screen starts with a line"
	}

one_past : Notifications.Outcome
one_past = Scheduled({ waiting: 1, past: 1, beyond: 0 })

expect says(FakeHost.settled(init(), program, [NotificationStatus(NotDetermined)])) == "Not asked"
expect says(FakeHost.settled(init(), program, [NotificationStatus(Denied)])) == "Notifications are off"
expect says(FakeHost.settled(init(), program, [NotificationStatus(Allowed), NotificationOutcome(one_past)])) == "1 waiting, 1 past, 0 beyond"
expect says(FakeHost.settled(init(), program, [NotificationStatus(Allowed), NotificationOutcome(Failed("full"))])) == "Failed: full"
# Turned off in Settings after the check.
expect says(FakeHost.settled(init(), program, [NotificationStatus(Allowed), NotificationOutcome(Refused(Denied))])) == "Notifications are off"
expect
	match time_of("2026-12-31 09:05") {
		Ok({ date, time }) => date == real(2026, December, 31) and Ok(time) == Dates.Time.of(9, 5)
		Err(NoTime) => Bool.False
	}
expect time_of("2026-02-30 09:05").is_err()
expect time_of("soon").is_err()
