## Counts primes in the background while a button goes on counting taps. The example of background
## work, and its test's fixture.
app [program] { pf: platform "../../main.roc", view: "../../../packages/view/roc/main.roc" }

import pf.Effect
import pf.FakeHost
import pf.FileImport
import pf.Foreground
import pf.Service
import view.View

## `below` is in the model, not a constant: Roc works out what depends only on constants as it compiles.
Model : { taps : U64, below : U64, primes : Primes }

Primes : [NotCounted, Counting, Counted(U64)]

Msg : [Tapped, Count, Found(U64)]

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
	match msg {
		Tapped => ({ ..model, taps: model.taps + 1 }, [])
		Count => ({ ..model, primes: Counting }, [Effect.in_background(|| primes_below(model.below), |count| Found(count))])
		Found(count) => ({ ..model, primes: Counted(count) }, [])
	}

# readme: end

## How many primes are below `end`, by trying every divisor: slow, on purpose.
primes_below : U64 -> U64
primes_below = |end| {
	var $count = 0
	var $n = 2
	while $n < end {
		if is_prime($n) {
			$count = $count + 1
		}
		$n = $n + 1
	}
	$count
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
		],
	)

primes_words : Primes -> Str
primes_words = |primes|
	match primes {
		NotCounted => "Not counted"
		Counting => "Counting"
		Counted(count) => "${count.to_str()} primes"
	}

line : Str -> View(Msg)
line = |words| View.element("ui-text", [], [Text(words)])

button : Str, Msg -> View(Msg)
button = |words, msg| View.hearing("ui-button", [], [View.tap("action", msg)], [Text(words)])

expect primes_below(2) == 0
expect primes_below(30) == 10
# Asked, then answered: the fake host does the work itself.
expect update(init().0, Count).0.primes == Counting
expect FakeHost.settled(update({ taps: 3, below: 30, primes: NotCounted }, Found(7)), program, []) == { taps: 3, below: 30, primes: Counted(7) }
expect FakeHost.answered(Effect.in_background(|| primes_below(30), |count| Found(count)), program, []) == [Found(10)]
