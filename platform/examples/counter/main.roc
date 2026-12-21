## A counter: a number, a button to add one, one to take one away, and a note. The smallest app
## on the tree platform, and its test's fixture.
# readme: header
app [program] { pf: platform "../../main.roc", tree: "../../../packages/tree/roc/main.roc" }
# readme: end

import pf.Effect
import pf.FileImport
import pf.Foreground
import pf.Service
import tree.Tree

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

view : Model -> Tree.Node(Msg)
view = |model|
	Tree.element(
		"ui-vstack",
		[],
		[
			Tree.element("ui-text", [], [Text(model.count.to_str())]),
			Tree.hearing("ui-button", [], [Tree.tap("action", Added)], [Text("+")]),
			Tree.hearing("ui-button", [], [Tree.tap("action", Taken)], [Text("-")]),
			Tree.hearing("ui-text-area", [("text", model.note)], [Tree.typed("text", |text| Noted(text))], []),
		],
	)
