## The platform's own, which no app can name: what the host keeps going for a model's subscriptions, each
## with a number of its own, so that what one stopped still had to say is not taken for the next one's.
import Subscription

Running :: { next : U64, going : List({ id : U64, source : Subscription.Source }) }.{

	## None yet.
	none : Running
	none = { next: 0, going: [] }

	## What is kept going once the app asks for `asked`, and what the host is to stop and to start for it.
	now : Running, List(Subscription(msg)) -> { running : Running, stop : List(U64), start : List({ id : U64, source : Subscription.Source }) }
	now = |{ next, going }, asked| {
		wanted = Subscription.kept_going(asked)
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
	numbered : Running, U64 -> Try(Subscription.Source, [Stopped])
	numbered = |running, id| running.going.find_first(|each| each.id == id).map_ok(|each| each.source).map_err(|_| Stopped)
}

ticks : List(U64) -> List(Subscription(U64))
ticks = |lengths| lengths.map(|length| Subscription.every(Milliseconds(length), length))

# The same thing asked for twice is one source; what stays keeps its number, and a new one's is new.
expect {
	first = Running.now(Running.none, ticks([5, 7, 5]))
	second = Running.now(first.running, ticks([7, 9]))
	third = Running.now(second.running, ticks([5]))
	first.start == [{ id: 0, source: Clock(5) }, { id: 1, source: Clock(7) }]
		and second.stop == [0] and second.start == [{ id: 2, source: Clock(9) }]
		and third.stop == [1, 2] and third.start == [{ id: 3, source: Clock(5) }]
		and third.running.numbered(0) == Err(Stopped)
}
