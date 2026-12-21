## The memo example's platform: one screen whose sum is a memo. The host holds the screen as an
## opaque box and the memo's input in a `MemoSlot`; each turn it asks for the input (the box lent),
## tells Roc whether it moved, and Roc keeps the sum or makes it again, then draws. A platform owns
## its memos: the glue gives each input its own Swift type, so the platform names the app's types.
platform ""
	requires {
		sum : Memo(Screen.Model, List(U64), U64),
		view : Screen.Model, U64 -> Str
	}
	exposes [Screen]
	packages {
		tree: "../../roc/main.roc",
	}
	provides {
		"roc_screen_add": add_for_host,
		"roc_screen_drop": drop_for_host,
		"roc_screen_input": input_for_host,
		"roc_screen_rename": rename_for_host,
		"roc_screen_start": start_for_host,
		"roc_screen_turn": turn_for_host,
	}
	targets: {
		arm64mac: {
			inputs: [app],
			output: Archive,
		},
	}

import Screen
import tree.Memo

## What the platform keeps of the screen between turns: the model, the sum last made, and whether
## the debug checks run (fixed at start).
Held : Box({ model : Screen.Model, made : Memo.Kept(U64), checking : Memo.Checking })

## The memo's input as it crosses to the host: the numbers, in a record so the glue declares a
## type for it.
Numbers := { numbers : List(U64) }

## A turn: what to hold next, what the screen shows, and what the turn did with the sum.
Turned := { held : Held, shown : Str, turned : Memo.Turned }

## The screen at start, nothing made.
start_for_host : Memo.Checking, Str, List(U64) -> Held
start_for_host = |checking, label, numbers| Box.box({ model: { label, numbers }, made: Unmade, checking })

## The memo's input (the box lent: the model keeps its numbers while the host holds them).
input_for_host : Held -> Numbers
input_for_host = |held| { numbers: Memo.input(sum, Box.unbox(held).model) }

# readme: turn
## A turn: the sum kept if the host found its input unmoved, else made, then the screen drawn.
turn_for_host : Held, Memo.Moved -> Turned
turn_for_host = |held, moved| {
	{ model, made: kept, checking } = Box.unbox(held)
	out = Memo.now(sum, kept, model, moved, checking)
	{
		held: Box.box({ model, made: Made(out), checking }),
		shown: view(model, out),
		turned: Memo.turned(kept, out, moved, checking),
	}
}

# readme: end

## A number added: the memo's input moves.
add_for_host : Held, U64 -> Held
add_for_host = |held, number| {
	screen = Box.unbox(held)
	Box.box({ ..screen, model: { ..screen.model, numbers: screen.model.numbers.append(number) } })
}

## The label changed: the memo's input does not move.
rename_for_host : Held, Str -> Held
rename_for_host = |held, label| {
	screen = Box.unbox(held)
	Box.box({ ..screen, model: { ..screen.model, label } })
}

## The screen, when the host is done with it.
drop_for_host : Held -> {}
drop_for_host = |_held| {}
