## A card drawn with `Draw`, as in any app.
app [card] { pf: platform "./platform.roc", ui: "../../roc/main.roc", view: "../../../view/roc/main.roc" }

import pf.Wish
import ui.Draw
import view.View

card : { name : Str, count : U64 } -> View(Wish)
card = |{ name, count }|
	Draw.vstack(
		{ padding: All(12) },
		[
			Draw.text("${name}: ${count.to_str()}", {}),
			Draw.lazy(lines, count),
			Draw.text_area(name, { test_id: TestId("name") }, |words| Rename(words)),
			Draw.button("Add", { test_id: TestId("add") }, Add),
		],
	)

lines : U64 -> View(Wish)
lines = |count| Draw.vstack({}, List.repeat("A line", count).map(|line| Draw.text(line, {})))
