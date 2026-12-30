## The stack test's fixture: it calls itself as deep as it is told, in a turn or in the background.
app [program] { pf: platform "../../main.roc", view: "../../../packages/view/roc/main.roc" }

import pf.Effect
import pf.Job
import view.View

Model : { deepest : U64 }

Msg : [Go(Str), GoBehind(Str), Went(U64)]

program = { init, update, view, opening: Closed, subscriptions: |_| [], websites: Only([]) }

init : () -> (Model, List(Effect(Msg)))
init = || ({ deepest: 0 }, [])

update : Model, Msg -> (Model, List(Effect(Msg)))
update = |model, msg|
	match msg {
		Go(levels) => ({ deepest: down(levels_in(levels)) }, [])
		GoBehind(levels) => (model, [Effect.start(Job.in_background(|| down(levels_in(levels)), |deepest| Went(deepest)))])
		Went(deepest) => ({ deepest: deepest }, [])
	}

levels_in : Str -> U64
levels_in = |words| U64.from_str(words) ?? 0

## Something is left to do after each call, so none is a loop.
down : U64 -> U64
down = |levels| if (levels == 0) 0 else 1 + down(levels - 1)

view : Model -> View(Msg)
view = |model|
	View.hearing("ui-text-area", [], [View.typed("turn", |levels| Go(levels)), View.typed("behind", |levels| GoBehind(levels))], [Text(model.deepest.to_str())])

expect update(init().0, Go("5")).0 == { deepest: 5 }
