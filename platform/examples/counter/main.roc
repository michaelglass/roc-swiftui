## A counter: a number, a button to add one, one to take one away, and a note. The smallest app
## on the view platform, and its test's fixture.
# readme: header
app [program] { pf: platform "../../main.roc", view: "../../../packages/view/roc/main.roc" }
# readme: end

import pf.Effect
import pf.FileImport
import pf.Foreground
import pf.Service
import view.View

# readme: program
Model : { count : I64, note : Str }

Msg : [Added, Taken, Noted(Str)]

program = { init, update, view, services, opening, foreground }

## The counter uses no native service.
services : List(Service)
services = []

## The counter takes no file opened into it.
opening : FileImport.Opening(Msg)
opening = Closed

## Coming back to the app changes nothing.
foreground : Foreground(Msg)
foreground = Ignored

init : () -> (Model, List(Effect(Msg)))
init = || ({ count: 0, note: "" }, [])

# readme: end

## The counter asks nothing of the host: every turn's effects are none.
update : Model, Msg -> (Model, List(Effect(Msg)))
update = |model, msg|
	match msg {
		Added => ({ ..model, count: model.count + 1 }, [])
		Taken => ({ ..model, count: model.count - 1 }, [])
		Noted(text) => ({ ..model, note: text }, [])
	}

view : Model -> View(Msg)
view = |model|
	View.element(
		"ui-vstack",
		[],
		[
			View.element("ui-text", [], [Text(model.count.to_str())]),
			View.hearing("ui-button", [], [View.tap("action", Added)], [Text("+")]),
			View.hearing("ui-button", [], [View.tap("action", Taken)], [Text("-")]),
			View.hearing("ui-text-area", [("text", model.note)], [View.typed("text", |text| Noted(text))], []),
		],
	)
