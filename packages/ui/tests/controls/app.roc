## Some of SwiftUI's controls that have Swift of their own, on the embed test's platform: a slider sends its number,
## a collapsible section holds a text, a group of two holds a sheet while the name is "sheet", and a popover one while it is "closed sheet" or "popover sheet".
app [card] { pf: platform "../embed/platform.roc", ui: "../../roc/main.roc", view: "../../../view/roc/main.roc" }

import pf.Wish
import ui.Controls
import ui.Draw
import ui.Modifiers
import view.View

card : { name : Str, count : U64 } -> View(Wish)
card = |{ name, count }|
	Draw.vstack(
		{},
		[
			Draw.text("Heard ${name}", {}),
			Controls.slider(count.to_f64(), { bounds: { from: 0, to: if (name == "empty") 0 else 10 }, step: Given(0.5) }, |value| Rename(value.to_str()), []),
			Controls.disclosure_group("More", Bool.False, |open| Rename(if (open) "open" else "closed"), [Draw.text("Inside", {})].concat(if (name == "folded sheet") [Draw.sheet({}, Rename("put away"), Draw.text("On a sheet", {}))] else [])),
			Draw.named("section", Controls.section("Section", Bool.True, |_| Rename("closed"), [Draw.text("First", {}), Draw.text("Second", {})].concat(if (name == "section sheet") [Draw.sheet({}, Rename("put away"), Draw.text("On a sheet", {}))] else []))),
			Draw.named("bare", if (name == "bare sheet") Draw.sheet({}, Rename("put away"), Draw.text("On a sheet", {})) else Draw.text("Bare", {})),
			Modifiers.popover(
				Draw.text("Under", {}),
				name == "popover" or name == "popover sheet",
				{},
				|_| Rename("closed"),
				[Draw.text("Over", {}), Draw.text("Over too", {})].concat(if (name == "closed sheet" or name == "popover sheet") [Draw.sheet({}, Rename("put away"), Draw.text("On the other sheet", {}))] else []),
			),
			Modifiers.layout_priority(Draw.text("No number", {}), if (name == "empty") 0.0 / 0.0 else 1),
			Modifiers.grid_cell_columns(Draw.text("No columns", {}), if (name == "empty") -1 else 1),
			Controls.group([Draw.text("One", {}), Draw.text("Two", {})].concat(if (name == "sheet") [Draw.sheet({}, Rename("put away"), Draw.text("On the sheet", {}))] else [])),
		],
	)
