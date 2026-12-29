## The memo fixture's platform: a thin platform of the app's own, so each memo's input crosses
## at its concrete type. The host (Harness/) holds each screen's state as an opaque box and, per
## showing turn, the memo's input as a `RocOwned` in a `MemoSlot`. `Memo` comes from the
## package, packages/view/roc/, which the app names in its own header too.
##
## The entries that only read a screen (`…_memo_input`) take the box lent (the glue's
## `lending:` variants): the host keeps its own reference, so a model's lists stay held by the
## model while the host holds the input.
platform ""
	requires {
		mapped : Memo(Screens.Model, List(U64), U64),
		sum : Memo(Screens.Model, List(U64), U64),
		view : Screens.Model, U64 -> Screens.Drawn,
		wide : Memo(Screens.WideModel, WideInput, U64)
	}
	exposes [Screens, WideInput]
	packages {
		view: "../../roc/main.roc",
	}
	provides {
		"roc_fixture_view_of": fixture_view_of_for_host,
		"roc_mapped_memo_input": mapped_memo_input_for_host,
		"roc_mapped_turn": mapped_turn_for_host,
		"roc_sum_drop": sum_drop_for_host,
		"roc_sum_event": sum_event_for_host,
		"roc_sum_memo_input": sum_memo_input_for_host,
		"roc_sum_start": sum_start_for_host,
		"roc_sum_turn": sum_turn_for_host,
		"roc_wide_drop": wide_drop_for_host,
		"roc_wide_input": wide_input_for_host,
		"roc_wide_move": wide_move_for_host,
		"roc_wide_start": wide_start_for_host,
		"roc_wide_turn": wide_turn_for_host,
	}
	targets: {
		arm64mac: {
			inputs: [app],
			output: Archive,
		},
	}

import Screens
import WideInput
import view.Memo

# ── The sum screen (and the same screen drawn by `mapped`) ──────────────────────────────────

## What the platform keeps of the sum screen: the model, the memo's data, and whether the debug
## checks run, fixed at start.
SumHeld : Box({ model : Screens.Model, made : Memo.Kept(U64), checking : Memo.Checking })

## The sum memo's input as it crosses: the list, in a record so the glue declares a type for
## it. Its memory is the list's words, as the list's own would be.
Items := { items : List(U64) }

## The sum screen's memo input as a turn finds it: none while the screen is behind, so the host
## can feed its slot only while the screen shows.
SumInput := [Behind, Showing(Items)]

## A showing turn's result: the state, what it drew, and what it did with the memo's data.
SumTurned := { held : SumHeld, drawn : Screens.Drawn, turned : Memo.Turned }

## The sum screen at start, holding `items`, behind, nothing made.
sum_start_for_host : Memo.Checking, List(U64) -> SumHeld
sum_start_for_host = |checking, items| Box.box({ model: Screens.start(items), made: Unmade, checking })

## The sum memo's input (the box lent): `select` runs only while the screen shows.
sum_memo_input_for_host : SumHeld -> SumInput
sum_memo_input_for_host = |held| memo_input(sum, Box.unbox(held).model)

## The `mapped` memo's input (the box lent).
mapped_memo_input_for_host : SumHeld -> SumInput
mapped_memo_input_for_host = |held| memo_input(mapped, Box.unbox(held).model)

## `memo`'s input from `model`, only while the screen shows.
memo_input : Memo(Screens.Model, List(U64), U64), Screens.Model -> SumInput
memo_input = |memo, model|
	match model.shown {
		Behind => Behind
		Front => Showing({ items: Memo.input(memo, model) })
	}

## A showing turn by `sum`: its data kept or made as the host found the input, then drawn.
sum_turn_for_host : SumHeld, Memo.Moved -> SumTurned
sum_turn_for_host = |held, moved| sum_turn(sum, held, moved)

## A showing turn by `mapped`.
mapped_turn_for_host : SumHeld, Memo.Moved -> SumTurned
mapped_turn_for_host = |held, moved| sum_turn(mapped, held, moved)

sum_turn : Memo(Screens.Model, List(U64), U64), SumHeld, Memo.Moved -> SumTurned
sum_turn = |memo, held, moved| {
	{ model, made: kept, checking } = Box.unbox(held)
	out = Memo.now(memo, kept, model, moved, checking)
	{
		held: Box.box({ model, made: Made(out), checking }),
		drawn: view(model, out),
		turned: Memo.turned(kept, out, moved, checking),
	}
}

## The sum screen after `event`; its memo's data kept, shown or behind.
sum_event_for_host : SumHeld, Screens.Event -> SumHeld
sum_event_for_host = |held, event| {
	screen = Box.unbox(held)
	Box.box({ ..screen, model: Screens.update(screen.model, event) })
}

## The sum screen, when the host is done with it.
sum_drop_for_host : SumHeld -> {}
sum_drop_for_host = |_held| {}

## The view drawn with a start's model and `made` as its data: what the screen must draw once
## its memo made `made`.
fixture_view_of_for_host : U64 -> Screens.Drawn
fixture_view_of_for_host = |made| view(Screens.start([]), made)

# ── The wide screen ─────────────────────────────────────────────────────────────────────────

WideHeld : Box({ model : Screens.WideModel, made : Memo.Kept(U64), checking : Memo.Checking })

## The wide screen at start, shown, nothing made.
wide_start_for_host : Memo.Checking -> WideHeld
wide_start_for_host = |checking| Box.box({ model: Screens.wide_start, made: Unmade, checking })

## The wide memo's input (the box lent).
wide_input_for_host : WideHeld -> WideInput
wide_input_for_host = |held| Memo.input(wide, Box.unbox(held).model)

## A turn of the wide screen.
wide_turn_for_host : WideHeld, Memo.Moved -> WideHeld
wide_turn_for_host = |held, moved| {
	{ model, made: kept, checking } = Box.unbox(held)
	Box.box({ model, made: Made(Memo.now(wide, kept, model, moved, checking)), checking })
}

## The wide screen with one field of its input moved (`Screens.wide_moved`).
wide_move_for_host : WideHeld, U8 -> WideHeld
wide_move_for_host = |held, which| {
	screen = Box.unbox(held)
	Box.box({ ..screen, model: Screens.wide_moved(screen.model, which) })
}

## The wide screen, when the host is done with it.
wide_drop_for_host : WideHeld -> {}
wide_drop_for_host = |_held| {}
