## Notifications at times typed ("2026-12-31 09:00", a line each), for their test on a simulator
## (run.sh), which cannot wait for an example's set days.
app [program] { pf: platform "../../main.roc", tree: "../../../packages/tree/roc/main.roc" }

import pf.Dates
import pf.Effect
import pf.FakeHost
import pf.FileImport
import pf.Foreground
import pf.Notifications
import pf.Service
import tree.Tree

## The set last typed, and how it stands.
Model : { set : List(Notifications.Notification), stands : Stands }

Stands : [Waiting, NotAsked(Notifications.Asker), Off, On({ scheduler : Notifications.Scheduler, last : Str })]

Msg : [
	Returned,
	Allow(Notifications.Asker),
	Answered(Notifications.Access),
	Came(Notifications.Scheduler, Try(Notifications.Scheduled, Notifications.Unscheduled)),
	Typed(Notifications.Scheduler, Str),
]

program = { init, update, view, services, opening, foreground }

services : List(Service)
services = [Notifications]

opening : FileImport.Opening(Msg)
opening = Closed

foreground : Foreground(Msg)
foreground = Heard(Returned)

init : () -> (Model, List(Effect(Msg)))
init = || ({ set: [], stands: Waiting }, [Effect.check_notifications(|access| Answered(access))])

update : Model, Msg -> (Model, List(Effect(Msg)))
update = |model, msg|
	match msg {
		Returned => (model, [Effect.check_notifications(|access| Answered(access))])
		Allow(asker) => ({ ..model, stands: Waiting }, [Effect.ask_notifications(asker, |access| Answered(access))])
		Answered(NotAsked(asker)) => ({ ..model, stands: NotAsked(asker) }, [])
		Answered(Denied) => ({ ..model, stands: Off }, [])
		Answered(Allowed(scheduler)) => scheduling(model.set, scheduler)
		Came(scheduler, Ok({ waiting, past, beyond })) => ({ ..model, stands: On({ scheduler, last: "${waiting.to_str()} waiting, ${past.to_str()} past, ${beyond.to_str()} beyond" }) }, [])
		Came(scheduler, Err(Failed(why))) => ({ ..model, stands: On({ scheduler, last: "Failed: ${why}" }) }, [])
		Came(_, Err(NotAllowed(NotAsked(asker)))) => ({ ..model, stands: NotAsked(asker) }, [])
		Came(_, Err(NotAllowed(Denied))) => ({ ..model, stands: Off }, [])
		Typed(scheduler, words) => scheduling(words.split_on("\n").keep_oks(card_at), scheduler)
	}

scheduling : List(Notifications.Notification), Notifications.Scheduler -> (Model, List(Effect(Msg)))
scheduling = |set, scheduler| (
	{ set, stands: On({ scheduler, last: "Scheduling" }) },
	[Effect.schedule_notifications(scheduler, set, |came| Came(scheduler, came))],
)

## The card due at the time in "2026-12-31 09:00".
card_at : Str -> Try(Notifications.Notification, [NoTime])
card_at = |words|
	match words.split_on(" ").map(|part| part.split_on(if (part.contains(":")) ":" else "-")) {
		[[year, month, day], [hour, minute]] =>
			match (U16.from_str(year), I64.from_str(month), U8.from_str(day), U8.from_str(hour), U8.from_str(minute)) {
				(Ok(in_year), Ok(in_month), Ok(on_day), Ok(at_hour), Ok(at_minute)) =>
					match (Dates.Month.from_i64(in_month), Dates.Time.of(at_hour, at_minute)) {
						(Ok(real_month), Ok(time)) =>
							match Dates.Date.of(in_year, real_month, on_day) {
								Ok(date) => Ok({ title: "Post a card", body: "Due at ${hour}:${minute}", date, time })
								Err(_) => Err(NoTime)
							}
						_ => Err(NoTime)
					}
				_ => Err(NoTime)
			}
		_ => Err(NoTime)
	}

view : Model -> Tree.Node(Msg)
view = |model|
	Tree.element(
		"ui-vstack",
		[],
		match model.stands {
			Waiting => [line("Waiting")]
			NotAsked(asker) => [line("Not asked"), Tree.hearing("ui-button", [], [Tree.tap("action", Allow(asker))], [Text("Remind me")])]
			Off => [line("Notifications are off")]
			On({ scheduler, last }) => [line(last), Tree.hearing("ui-text-area", [], [Tree.typed("text", |words| Typed(scheduler, words))], [])]
		},
	)

line : Str -> Tree.Node(Msg)
line = |words| Tree.element("ui-text", [], [Text(words)])

expect
	match card_at("2026-12-31 09:05") {
		Ok({ body, date, time, .. }) => body == "Due at 09:05" and Ok(date) == Dates.Date.of(2026, December, 31) and Ok(time) == Dates.Time.of(9, 5)
		Err(NoTime) => Bool.False
	}
expect card_at("2026-02-30 09:05").is_err()
expect card_at("soon").is_err()
expect
	match FakeHost.settled(init(), program, [NotificationStatus(Allowed), NotificationOutcome(Scheduled({ waiting: 0, past: 0, beyond: 0 }))]).stands {
		On({ last, .. }) => last == "0 waiting, 0 past, 0 beyond"
		_ => Bool.False
	}
