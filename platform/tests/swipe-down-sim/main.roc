## A queue of cards that a swipe takes to either side or down, for their test on a simulator
## (run.sh). A card holds a scroll, whose words fit it or are taller than it, or is itself in a
## page that scrolls.
app [program] { pf: platform "../../main.roc", tree: "../../../packages/tree/roc/main.roc", ui: "../../../packages/ui/roc/main.roc" }

import pf.Effect
import pf.FileImport
import pf.Foreground
import pf.Service
import tree.Tree
import ui.Draw
import ui.Find

## The ways the cards have gone, in order, and what scrolls.
Model : { gone : List(Str), scrolls : Scrolls }

## Nothing (the words fit), the words on the card, or the page around it.
Scrolls : [Nothing, Words, Page]

Msg : [Went(Str), Scrolling(Scrolls)]

program = { init, update, view, services, opening, foreground }

services : List(Service)
services = []

opening : FileImport.Opening(Msg)
opening = Closed

foreground : Foreground(Msg)
foreground = Ignored

init : () -> (Model, List(Effect(Msg)))
init = || ({ gone: [], scrolls: Nothing }, [])

update : Model, Msg -> (Model, List(Effect(Msg)))
update = |model, msg|
	match msg {
		Went(way) => ({ ..model, gone: model.gone.append(way) }, [])
		Scrolling(scrolls) => ({ ..model, scrolls }, [])
	}

view : Model -> Tree.Node(Msg)
view = |model|
	Draw.vstack(
		{ padding: All(16), alignment: Fill, height: Fill },
		[
			Draw.text("Gone: ${Str.join_with(model.gone, " ")}", { test_id: TestId("gone") }),
			Draw.button("Short words", { test_id: TestId("short") }, Scrolling(Nothing)),
			Draw.button("Long words", { test_id: TestId("long") }, Scrolling(Words)),
			Draw.button("In a page", { test_id: TestId("page") }, Scrolling(Page)),
			match model.scrolls {
				Nothing => card(words(3))
				Words => card(words(60))
				Page => Draw.scroll({ height: Fill }, Draw.vstack({ alignment: Fill }, [card(words(3)), words(60)]))
			},
		],
	)

card : Tree.Node(Msg) -> Tree.Node(Msg)
card = |held|
	Draw.swipe(
		{ left: "No", right: "Yes", test_id: TestId("card") },
		{ left: Went("left"), right: Went("right"), down: Leaves({ name: "Skip", says: Went("down") }) },
		Draw.box(
			{ fill: Adaptive({ light: 0xe5f1ff, dark: 0x1c2a3a }), radius: Points(12), width: Fill, height: Fixed(420) },
			Draw.scroll({ padding: All(16), width: Fill, height: Fill }, held),
		),
	)

words : U64 -> Tree.Node(Msg)
words = |count| Draw.vstack({ width: Fill }, List.repeat("A line", count).map_with_index(|line, index| Draw.text("${line} ${index.to_str()}", {})))

# Each way is heard, and VoiceOver's name for down goes with it.
expect {
	drawn = view(init().0)
	went = |way| Tree.dispatch(drawn, Find.path_of(drawn, "card"), way, []) == Msg(Went(way))
	went("left") and went("right") and went("down")
}
