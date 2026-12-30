## A count and two buttons, drawn with `packages/ui`: the example in the repository's README.
# readme: app
app [program] {
	pf: platform "../../main.roc",
	ui: "../../../packages/ui/roc/main.roc",
	view: "../../../packages/view/roc/main.roc",
}

import pf.Effect
import view.View
import ui.Draw

Model : { count : I64 }

Msg : [Increment, Decrement]

program = { init, update, view, opening: Closed, subscriptions: |_| [], websites: Only([]) }

init : () -> (Model, List(Effect(Msg)))
init = || ({ count: 0 }, [])

update : Model, Msg -> (Model, List(Effect(Msg)))
update = |model, msg|
	match msg {
		Increment => ({ count: model.count + 1 }, [])
		Decrement => ({ count: model.count - 1 }, [])
	}

view : Model -> View(Msg)
view = |model|
	Draw.vstack(
		{ spacing: Points(12) },
		[
			Draw.button("+", {}, Increment),
			Draw.text(model.count.to_str(), {}),
			Draw.button("-", {}, Decrement),
		],
	)
# readme: end

expect update({ count: 1 }, Increment).0 == { count: 2 }
expect update({ count: 1 }, Decrement).0 == { count: 0 }
