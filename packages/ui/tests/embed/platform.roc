## A platform whose state is the host's own: no model, update or effect in Roc. It draws a card from what the
## host hands it, and says what a tap asks for.
platform ""
	requires {
		card : { name : Str, count : U64 } -> View(Wish)
	}
	exposes [Wish]
	packages {
		view: "../../../view/roc/main.roc",
	}
	provides {
		"roc_card_drop": drop_for_host,
		"roc_card_heard": heard_for_host,
		"roc_card_start": start_for_host,
		"roc_card_turn": turn_for_host,
	}
	targets: {
		arm64mac: {
			inputs: [app],
			output: Archive,
		},
	}

import Wish
import view.View

# readme: embed-roc
## A card on the screen, as the host keeps it between turns.
Held : Box({ drawn : View.Drawn(Wish) })

Turn := { held : Held, patches : List(U8) }

start_for_host : Str, U64 -> Turn
start_for_host = |name, count| {
	drawn = View.Drawn.first(card({ name, count }))
	{
		held: Box.box({ drawn: drawn }),
		patches: drawn.mounted(),
	}
}

turn_for_host : Held, Str, U64 -> Turn
turn_for_host = |held, name, count| {
	{ drawn, patches } = Box.unbox(held).drawn.turn(card({ name, count }))
	{
		held: Box.box({ drawn: drawn }),
		patches,
	}
}

Heard := { held : Held, asked : [Nothing, For(Wish)] }

heard_for_host : Held, List(U16), Str, List(U8) -> Heard
heard_for_host = |held, path, event, payload|
	match Box.unbox(held).drawn.heard(path, event, payload) {
		Msg(wish) => { held, asked: For(wish) }
		Ignored => { held, asked: Nothing }
	}

# readme: end

drop_for_host : Held -> {}
drop_for_host = |_held| {}
