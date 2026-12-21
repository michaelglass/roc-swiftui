## Notifications the phone shows at a time the app sets, with no server (iOS's local
## notifications), behind iOS's permission prompt. What the app may do depends on what the person
## allowed (`Access`), as with the address book: an `Asker` comes only with `NotAsked`, a
## `Scheduler` only with `Allowed`. The app hands over the whole set each time
## (`Effect.schedule_notifications`), in place of the one before: it never has to say what changed.
## iOS holds 64 at most, so the host keeps the soonest and says how many it left out; an app that
## schedules again each time it is opened gets to those in time.
import Dates

Notifications := [].{

	## Access as the host reports it: not yet asked, refused by the person, or allowed. (iOS's
	## provisional and ephemeral access, which this platform never asks for, are `Allowed`.)
	Status := [NotDetermined, Denied, Allowed].{
		is_eq : _
	}

	## Access as the app sees it: each case holds what the app may do in it, and only that. Once
	## `Denied`, only the person can change it, in Settings (`Effect.open_settings`).
	Access := [NotAsked(Notifications.Asker), Denied, Allowed(Notifications.Scheduler)].{
		is_eq : _
	}

	## Permission to show iOS's prompt, which shows once per install. Only `NotAsked` carries one.
	Asker :: {}.{
		is_eq : _
	}

	## Permission to schedule. Only `Allowed` carries one. The person can turn notifications off in
	## Settings while the app holds one, so scheduling can still come back `NotAllowed`.
	Scheduler :: {}.{
		is_eq : _
	}

	## A notification: its title, the words under it, and when it shows, once, by the phone's
	## clock.
	Notification := { title : Str, body : Str, date : Dates.Date, time : Dates.Time }.{
		is_eq : _
	}

	## A notification as the host does it: its date and time as numbers.
	Planned := { title : Str, body : Str, year : I64, month : I64, day : I64, hour : I64, minute : I64 }.{
		is_eq : _
	}

	## What came of scheduling a set: how many wait to be shown, how many were left out because
	## their time had passed, and how many because iOS holds no more (the latest ones).
	Scheduled := { waiting : U64, past : U64, beyond : U64 }.{
		is_eq : _
	}

	## Why nothing was scheduled: the person has not allowed it (the set before stays, unshown
	## while refused), or iOS failed, with its words (then none of the app's notifications wait).
	Unscheduled : [NotAllowed(Notifications.Withheld), Failed(Str)]

	## Access that lets the app schedule nothing.
	Withheld := [NotAsked(Notifications.Asker), Denied].{
		is_eq : _
	}

	## What came of scheduling, in the host's words.
	Outcome := [Scheduled(Notifications.Scheduled), Refused(Notifications.Refusal), Failed(Str)]

	## A refusal in the host's words.
	Refusal := [NotDetermined, Denied].{
		is_eq : _
	}

	## A notification as the host does it.
	planned : Notifications.Notification -> Notifications.Planned
	planned = |{ title, body, date, time }| {
		title,
		body,
		year: date.year().to_i64(),
		month: date.month().to_u8().to_i64(),
		day: date.day().to_u8().to_i64(),
		hour: time.hour().to_i64(),
		minute: time.minute().to_i64(),
	}

	## Tests and the platform only (`platform/scripts/leave-unforged.sh`): access from the host's
	## words.
	allowed_of : Notifications.Status -> Notifications.Access
	allowed_of = |status|
		match status {
			NotDetermined => NotAsked({})
			Denied => Denied
			Allowed => Allowed({})
		}

	## Tests and the platform only (`platform/scripts/leave-unforged.sh`): what came of
	## scheduling, as the app hears it. A refusal can carry an `Asker`.
	scheduled_of : Notifications.Outcome -> Try(Notifications.Scheduled, Notifications.Unscheduled)
	scheduled_of = |outcome|
		match outcome {
			Scheduled(scheduled) => Ok(scheduled)
			Refused(NotDetermined) => Err(NotAllowed(NotAsked({})))
			Refused(Denied) => Err(NotAllowed(Denied))
			Failed(why) => Err(Failed(why))
		}
}
