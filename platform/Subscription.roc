## What an app listens to while its model says so: `program.subscriptions` gives the whole list for a
## model, and after every turn the platform starts what is new in it and stops what has gone. So the app
## never stops one itself, and none goes on in a state that has no use for it. A message is made by the
## list of the model as it stands when the thing happens. Two that listen to the same thing both hear it.
import Job
import Native

Subscription(msg) :: [
	Every({ milliseconds : U64, msg : msg }),
	Listening({ to : Str, asking : Str, said : Str -> msg, ended : Native.Ending -> msg }),
	Returning(msg),
].{

	## `msg`, each time `wait` has passed. While iOS has the app asleep none are heard, and those missed are
	## not made up for. Another length is another subscription, counted from its start.
	every : Job.Wait, msg -> Subscription(msg)
	every = |wait, msg| Every({ milliseconds: Job.milliseconds(wait), msg })

	## A service of the app's own, asked for `asking`; `made` makes a message of each thing it says, and of
	## its end. Asking it for something else is another subscription. One that has ended starts again
	## only once the model has been without it. It needs no `Service`: the app's own Swift is in the app
	## whatever its Roc uses.
	listen : Native.Listening(asked, said), asked, (Native.Heard(said) -> msg) -> Subscription(msg)
	listen = |service, asking, made| Listening({
		to: Native.Listening.name(service),
		asking: Native.Listening.ask(service, asking),
		said: |words| made(Said(Native.Listening.read(service, words))),
		ended: |ending| made(Ended(ending)),
	})

	## `msg` when the person comes back to the app, having left it for the Home Screen, another app or a
	## locked phone, as an app that shows today's date asks for it again. A launch is no return: `init` is
	## what hears that.
	returning : msg -> Subscription(msg)
	returning = |msg| Returning(msg)

	## What the host keeps going: a clock, or a listening to a service.
	Source := [Clock(U64), Service({ to : Str, asking : Str })].{
		is_eq : _
	}

	## The platform only: the subscriptions kept going, each with a number of its own, so that what one
	## stopped still had to say is not taken for the next one's.
	Running :: { next : U64, going : List({ id : U64, source : Subscription.Source }) }.{

		## None yet.
		none : Subscription.Running
		none = { next: 0, going: [] }

		## What is kept going once the app asks for `asked`, and what the host is to stop and to start for it.
		now : Subscription.Running, List(Subscription(msg)) -> { running : Subscription.Running, stop : List(U64), start : List({ id : U64, source : Subscription.Source }) }
		now = |{ next, going }, asked| {
			wanted = asked.fold(
				[],
				|so_far, each| match source_of(each) {
					Ok(one) if !so_far.contains(one) => so_far.append(one)
					_ => so_far
				},
			)
			kept = going.keep_if(|each| wanted.contains(each.source))
			new = wanted.keep_if(|one| !going.any(|was| was.source == one))
			start = new.map_with_index(|one, i| { id: next + i, source: one })
			{
				running: { next: next + start.len(), going: kept.concat(start) },
				stop: going.keep_if(|each| !wanted.contains(each.source)).map(|each| each.id),
				start,
			}
		}

		## The source numbered `id`, unless it was stopped.
		numbered : Subscription.Running, U64 -> Try(Subscription.Source, [Stopped])
		numbered = |running, id| running.going.find_first(|each| each.id == id).map_ok(|each| each.source).map_err(|_| Stopped)
	}

	## What happened: the person came back, a clock's time passed, or a service said something or ended.
	Happened := [CameBack, Passed(U64), Said({ to : Str, asking : [Whatever, Exactly(Str)], words : Str }), Ended({ to : Str, asking : [Whatever, Exactly(Str)], ending : Native.Ending })]

	## The platform and its fake host only: the messages `asked` makes of what happened.
	heard : List(Subscription(msg)), Subscription.Happened -> List(msg)
	heard = |asked, happened|
		asked.keep_oks(
			|each|
				match (each, happened) {
					(Returning(msg), CameBack) => Ok(msg)
					(Every({ milliseconds, msg }), Passed(time)) if time == milliseconds => Ok(msg)
					(Listening(l), Said({ to, asking, words })) if is_for(l.to, l.asking, to, asking) => Ok((l.said)(words))
					(Listening(l), Ended({ to, asking, ending })) if is_for(l.to, l.asking, to, asking) => Ok((l.ended)(ending))
					_ => Err(NotHeard)
				},
		)

	## The fake host only: what is kept going for `asked`.
	kept_going : List(Subscription(msg)) -> List(Subscription.Source)
	kept_going = |asked| asked.keep_oks(source_of)
}

is_for : Str, Str, Str, [Whatever, Exactly(Str)] -> Bool
is_for = |name, asks, to, asking|
	name == to and match asking {
		Whatever => Bool.True
		Exactly(words) => words == asks
	}

source_of : Subscription(msg) -> Try(Subscription.Source, [NothingToKeepGoing])
source_of = |each|
	match each {
		Every({ milliseconds, .. }) => Ok(Clock(milliseconds))
		Listening({ to, asking, .. }) => Ok(Service({ to, asking }))
		Returning(_) => Err(NothingToKeepGoing)
	}

ticks : List(U64) -> List(Subscription(U64))
ticks = |lengths| lengths.map(|length| Subscription.every(Milliseconds(length), length))

# The same thing asked for twice is one source; what stays keeps its number, and a new one's is new.
expect {
	first = Subscription.Running.now(Subscription.Running.none, ticks([5, 7, 5]))
	second = Subscription.Running.now(first.running, ticks([7, 9]))
	third = Subscription.Running.now(second.running, ticks([5]))
	first.start == [{ id: 0, source: Clock(5) }, { id: 1, source: Clock(7) }]
		and second.stop == [0] and second.start == [{ id: 2, source: Clock(9) }]
		and third.stop == [1, 2] and third.start == [{ id: 3, source: Clock(5) }]
		and third.running.numbered(0) == Err(Stopped)
}

expect Subscription.heard(ticks([5, 7, 5]), Passed(5)) == [5, 5]
