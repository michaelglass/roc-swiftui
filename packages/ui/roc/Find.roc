## Finding elements in a view drawn with `Draw` as a person or a UI test would: the controls (each
## element that hears an event), and an element by the name UI tests know it by (`Ui.TestId`,
## sent as `data-testid`). The test id is `Ui`'s word, so finding by it is here: `packages/view`
## knows no attribute name.

import view.View
import Draw
import Ui

Find := [].{

	## An element that hears an event: its path, its test id (or none) and its events.
	Control : { path : List(U16), test_id : Ui.TestId, events : List(Str) }

	## Each element of `view` that hears an event, root first. For tests, and to find a control
	## as a person would.
	controls : View(msg) -> List(Find.Control)
	controls = |view| controls_at(view, [])

	## The path of the one control in `view` UI tests know as `id`.
	path_of : View(msg), Str -> List(U16)
	path_of = |view, id|
		match Find.controls(view).keep_if(|c| c.test_id == TestId(id)) {
			[one] => one.path
			_ => crash "test: not exactly one control known as ${id}"
		}

	## Whether `node` is an element UI tests know as `id`.
	known_as : View(msg), Str -> Bool
	known_as = |node, id|
		match View.look(node) {
			Element({ attrs, .. }) => attrs.contains((test_name, id))
			Text(_) => Bool.False
		}
}

## The test id's attribute name, as `Ui` spells it.
test_name : Str
test_name = Ui.AttrName.to_str(TestId)

## Each element of `node` (at `path`) that hears an event, root first.
controls_at : View(msg), List(U16) -> List(Find.Control)
controls_at = |node, path|
	match View.look(node) {
		Text(_) => []
		Element({ attrs, on, kids, .. }) => {
			test_id =
				match attrs.find_first(|(name, _)| name == test_name) {
					Ok((_, id)) => TestId(id)
					Err(_) => Untested
				}
			own = if (on.is_empty()) [] else [{ path, test_id, events: on.map(|l| l.event) }]
			kids.map_with_index(|kid, index| (kid, index)).fold(own, |so_far, (kid, index)| so_far.concat(controls_at(kid, path.append(index.to_u16_wrap()))))
		}
	}

# ── Tests ─────────────────────────────────────────────────────────────────────────────────────

## A box known as "card" holding a text, then a button known as "go" and one known by nothing.
sample : View([Go, Stop])
sample =
	Draw.vstack(
		{},
		[
			Draw.box({ test_id: TestId("card") }, Draw.text("Hello", {})),
			Draw.button("Go", { test_id: TestId("go") }, Go),
			Draw.button("Stop", {}, Stop),
		],
	)

# Only what hears an event is a control, in order, with its test id and events.
expect Find.controls(sample) == [{ path: [1], test_id: TestId("go"), events: ["action"] }, { path: [2], test_id: Untested, events: ["action"] }]

expect Find.path_of(sample, "go") == [1]

# A toggle is a control that hears `is-on`.
expect Find.controls(Draw.vstack({}, [Draw.toggle("Rest timer", Bool.True, { test_id: TestId("rest") }, |on| on)])) == [{ path: [0], test_id: TestId("rest"), events: ["is-on"] }]

# A card that is swiped hears each side.
expect Find.controls(Draw.swipe({ left: "Skip", right: "Keep", test_id: TestId("card") }, { left: Stop, right: Go }, Draw.text("Ada", {}))) == [{ path: [], test_id: TestId("card"), events: ["left", "right"] }]

expect Find.known_as(sample, "card") == Bool.False

expect
	match View.look(sample) {
		Element({ kids, .. }) => kids.map(|kid| Find.known_as(kid, "card")) == [Bool.True, Bool.False, Bool.False]
		Text(_) => Bool.False
	}
