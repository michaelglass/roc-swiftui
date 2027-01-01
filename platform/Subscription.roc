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

	## What happened: the person came back, a clock's time passed, or a service said something or ended.
	Happened := [CameBack, Passed(U64), Said({ to : Str, asking : Str, words : Str }), Ended({ to : Str, asking : Str, ending : Native.Ending })]

	## The platform and its fake host only: the messages `asked` makes of what happened.
	heard : List(Subscription(msg)), Subscription.Happened -> List(msg)
	heard = |asked, happened|
		asked.keep_oks(
			|each|
				match (each, happened) {
					(Returning(msg), CameBack) => Ok(msg)
					(Every({ milliseconds, msg }), Passed(time)) if time == milliseconds => Ok(msg)
					(Listening(l), Said({ to, asking, words })) if l.to == to and l.asking == asking => Ok((l.said)(words))
					(Listening(l), Ended({ to, asking, ending })) if l.to == to and l.asking == asking => Ok((l.ended)(ending))
					_ => Err(NotHeard)
				},
		)

	## The platform and its fake host only: what the host keeps going for `asked`, each once.
	kept_going : List(Subscription(msg)) -> List(Subscription.Source)
	kept_going = |asked|
		asked.fold(
			[],
			|so_far, each| match source_of(each) {
				Ok(one) if !so_far.contains(one) => so_far.append(one)
				_ => so_far
			},
		)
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

# One clock for two of a length, which both hear.
expect Subscription.kept_going(ticks([5, 7, 5])) == [Clock(5), Clock(7)]
expect Subscription.heard(ticks([5, 7, 5]), Passed(5)) == [5, 5]
