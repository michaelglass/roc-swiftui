## Something that takes a while, and that the app may stop or replace before it ends: a wait, a
## request over the web, long work, or listening to a service of the app's own. `Effect.start` starts one, `Effect.latest` one in place
## of another. Nothing is lost by stopping one, so what must finish (a save) is no job.
import Http
import Native
import Service

Job(msg) :: { needs : Service.Need, asked : Job.Asked(msg) }.{

	## What the host is asked to do.
	Asked(msg) := [
		After({ wait : Job.Wait, msg : msg }),
		Fetch({ request : Http.Request, done : Try(Http.Response, Http.Failure) -> msg }),
		Work(() -> Job.Step(msg)),
		Listen({ to : Str, asking : Str, said : Str -> msg, ended : Native.Ending -> msg }),
	]

	## How long to wait.
	Wait := [Milliseconds(U64), Seconds(U64)]

	## What a piece of work came to: a message on the way and the rest of the work, or the last one.
	Step(msg) := [More({ said : msg, rest : () -> Job.Step(msg) }), Last(msg)]

	## `msg`, heard once `wait` has passed. If iOS has the app asleep then, it is heard when the
	## person comes back.
	after : Job.Wait, msg -> Job(msg)
	after = |wait, msg| { needs: NoService, asked: After({ wait, msg }) }

	## A request over the web; `done` makes its answer's message.
	fetch : Http.Request, (Try(Http.Response, Http.Failure) -> msg) -> Job(msg)
	fetch = |request, done| { needs: Needs(Service.http), asked: Fetch({ request, done }) }

	## Listens to a service of the app's own, asking it for `asking`; `heard` makes a message of each thing it
	## says, and of its end. It goes on until the service ends it or the app stops it (`Effect.latest`,
	## `Effect.stop`), which tells the service to stop too. It needs no `Service`: the app's own Swift is in
	## the app whatever its Roc uses.
	listen : Native.Listening(asked, said), asked, (Native.Heard(said) -> msg) -> Job(msg)
	listen = |service, asking, heard| {
		needs: NoService,
		asked: Listen({
			to: Native.Listening.name(service),
			asking: Native.Listening.ask(service, asking),
			said: |words| heard(Said(Native.Listening.read(service, words))),
			ended: |ending| heard(Ended(ending)),
		}),
	}

	## `work` run on a background thread, so taps and drawing go on meanwhile; `done` makes its
	## answer's message. Give `work` what it needs from the model: it sees the model as it was when
	## asked, copies nothing, and cannot change it. Once begun it runs to its end, though a job
	## stopped is not heard; `in_steps` can be stopped on the way.
	in_background : (() -> answer), (answer -> msg) -> Job(msg)
	in_background = |work, done| { needs: NoService, asked: Work(|| Last(done(work()))) }

	## Background work in steps: `step` takes it a little further, from `from`, until it is `Done`.
	## The app hears `progress` after every step, and the work can be stopped between two. Each step
	## waits for the app to hear the one before, so make it worth some milliseconds.
	in_steps : { from : state, step : state -> [More(state), Done(answer)], progress : state -> msg, done : answer -> msg } -> Job(msg)
	in_steps = |{ from, step, progress, done }| { needs: NoService, asked: Work(stepping(from, step, progress, done)) }

	## The platform only: the service the job needs.
	needs : Job(msg) -> Service.Need
	needs = |job| job.needs

	## The platform only: what the host is asked to do.
	asked : Job(msg) -> Job.Asked(msg)
	asked = |job| job.asked
}

stepping : state, (state -> [More(state), Done(answer)]), (state -> msg), (answer -> msg) -> (() -> Job.Step(msg))
stepping = |from, step, progress, done|
	|| match step(from) {
		More(next) => More({ said: progress(next), rest: stepping(next, step, progress, done) })
		Done(answer) => Last(done(answer))
	}
