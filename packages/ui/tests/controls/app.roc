## Two of SwiftUI's controls that have Swift of their own, on the embed test's platform: a slider sends its number,
## and a collapsible section holds a text.
app [card] { pf: platform "../embed/platform.roc", ui: "../../roc/main.roc", view: "../../../view/roc/main.roc" }

import pf.Wish
import ui.Controls
import ui.Draw
import view.View

card : { name : Str, count : U64 } -> View(Wish)
card = |{ name, count }|
	Draw.vstack(
		{},
		[
			Draw.text("Heard ${name}", {}),
			Controls.slider(count.to_f64(), { bounds: { from: 0, to: 10 }, step: 0.5 }, |value| Rename(value.to_str()), []),
			Controls.disclosure_group("More", Bool.False, |open| Rename(if (open) "open" else "closed"), [Draw.text("Inside", {})]),
		],
	)
