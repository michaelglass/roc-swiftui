## A counter: change it into your app. `Model` is all it knows, `Msg` all that can happen; `update`
## says what each message changes, and `view` draws the model.
app [program] { pf: platform "../../platform/main.roc", ui: "../../packages/ui/roc/main.roc", view: "../../packages/view/roc/main.roc" }

import pf.Effect
import view.View
import ui.Draw
import ui.UiTest

Model : { count : I64 }

Msg : [Added(I64)]

## `services` lists what the app uses of iOS (contacts, storage, the web…), `opening` the files it takes
## from other apps, `foreground` what it hears when the person comes back: nothing yet.
program = { init, update, view, services: [], opening: Closed, foreground: Ignored }

init : () -> (Model, List(Effect(Msg)))
init = || ({ count: 0 }, [])

update : Model, Msg -> (Model, List(Effect(Msg)))
update = |model, msg|
	match msg {
		Added(more) => ({ count: model.count + more }, [])
	}

view : Model -> View(Msg)
view = |model|
	Draw.vstack(
		{ padding: All(24), spacing: Points(16), alignment: Center, width: Fill, height: Fill },
		[
			Draw.spacer(),
			Draw.text(model.count.to_str(), { font: Style(LargeTitle), weight: Bold }),
			Draw.button("Add one", { test_id: TestId("add") }, Added(1)),
			Draw.button("Take one away", { test_id: TestId("take") }, Added(-1)),
			Draw.spacer(),
		],
	)

# A tap on each button, as a person would. `roc test main.roc` runs it.
expect {
	counting = { name: "counting", steps: [See("0"), Tap("add"), Tap("add"), Tap("take"), See("1")] }
	UiTest.run(counting, { model: init().0, view, hear: |model, msg| update(model, msg).0 }) == Ok({ count: 1 })
}
