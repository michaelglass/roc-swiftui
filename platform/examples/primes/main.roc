## Counts primes in the background while a button goes on counting taps. The example of background
## work, and its test's fixture.
app [program] { pf: platform "../../main.roc", view: "../../../packages/view/roc/main.roc" }

import pf.Effect
import pf.FakeHost
import pf.FileImport
import pf.Foreground
import pf.Job
import pf.Service
import view.View

## `below` is in the model, not a constant: Roc works out what depends only on constants as it compiles.
Model : { taps : U64, below : U64, primes : Primes }

Primes : [NotCounted, Counting(Tally), Stopped(Tally), Counted(U64)]

## The primes found so far, below `next`.
Tally : { found : U64, next : U64 }

Msg : [Tapped, Count, Reached(Tally), Found(U64), Stop]

program = { init, update, view, services, opening, foreground }

## Background work is Roc, and needs no native service.
services : List(Service)
services = []

## The app takes no file opened into it.
opening : FileImport.Opening(Msg)
opening = Closed

## Coming back to the app changes nothing.
foreground : Foreground(Msg)
foreground = Ignored

init : () -> (Model, List(Effect(Msg)))
init = || ({ taps: 0, below: 1_000_000, primes: NotCounted }, [])

# readme: background
update : Model, Msg -> (Model, List(Effect(Msg)))
update = |model, msg|
	match (msg, model.primes) {
		(Tapped, _) => ({ ..model, taps: model.taps + 1 }, [])
		(Count, _) => ({ ..model, primes: Counting(none) }, [Effect.latest("count", counting(model.below))])
		(Reached(tally), _) => ({ ..model, primes: Counting(tally) }, [])
		(Found(count), _) => ({ ..model, primes: Counted(count) }, [])
		(Stop, Counting(tally)) => ({ ..model, primes: Stopped(tally) }, [Effect.stop("count")])
		(Stop, _) => (model, [])
	}

## The primes below `end`, counted ten thousand numbers at a time.
counting : U64 -> Job(Msg)
counting = |end|
	Job.in_steps({
		from: none,
		step: |tally| if (tally.next >= end) Done(tally.found) else More(counted(tally, U64.min(tally.next + 10_000, end))),
		progress: |tally| Reached(tally),
		done: |count| Found(count),
	})

# readme: end

none : Tally
none = { found: 0, next: 2 }

## `tally` taken on to `end`, by trying every divisor: a long way round, on purpose.
counted : Tally, U64 -> Tally
counted = |{ found, next }, end| {
	var $found = found
	var $n = next
	while $n < end {
		if is_prime($n) {
			$found = $found + 1
		}
		$n = $n + 1
	}
	{ found: $found, next: $n }
}

is_prime : U64 -> Bool
is_prime = |n| {
	var $divisor = 2
	while $divisor * $divisor <= n {
		if n % $divisor == 0 {
			return False
		}
		$divisor = $divisor + 1
	}
	True
}

view : Model -> View(Msg)
view = |model|
	View.element(
		"ui-vstack",
		[],
		[
			line("${model.taps.to_str()} taps"),
			button("Tap", Tapped),
			line(primes_words(model.primes)),
			button("Count primes", Count),
			button("Stop", Stop),
		],
	)

primes_words : Primes -> Str
primes_words = |primes|
	match primes {
		NotCounted => "Not counted"
		Counting({ found, next }) => "${found.to_str()} primes below ${next.to_str()} so far"
		Stopped({ found, next }) => "Stopped: ${found.to_str()} primes below ${next.to_str()}"
		Counted(count) => "${count.to_str()} primes"
	}

line : Str -> View(Msg)
line = |words| View.element("ui-text", [], [Text(words)])

button : Str, Msg -> View(Msg)
button = |words, msg| View.hearing("ui-button", [], [View.tap("action", msg)], [Text(words)])

expect counted(none, 30).found == 10
expect counted(counted(none, 7), 30) == counted(none, 30)
# Every step is heard, then the count.
expect FakeHost.answered(Effect.start(counting(20_001)), program, []) == [Reached({ found: 1229, next: 10_002 }), Reached({ found: 2262, next: 20_001 }), Found(2262)]
expect FakeHost.settled(update({ taps: 3, below: 30, primes: NotCounted }, Count), program, []) == { taps: 3, below: 30, primes: Counted(10) }
expect update({ taps: 0, below: 30, primes: Counting(none) }, Stop).0.primes == Stopped(none)
