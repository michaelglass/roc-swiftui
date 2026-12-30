## The random lists' app: how the test's codes are drawn.
app [drawn] { pf: platform "./platform.roc", view: "../../roc/main.roc" }

import view.View

## A view with a heading, a row for each of `codes`, and a footing. A code is a row's look, plus a
## hundred times its key. Its look is its words, the order of what it holds, and whether it hears a tap.
## Rows of key 0 have none, as any number of rows may.
drawn : List(U64) -> View({})
drawn = |codes| {
	rows = codes.map(
		|code| {
			row = row_of(code % 100)
			key = code // 100
			if (key == 0) row else View.keyed_one(key.to_str(), row)
		},
	)
	View.element("screen", [], [View.keyed_one("heading", words("heading"))].concat(rows).append(View.keyed_one("footing", words("footing"))))
}

words : Str -> View({})
words = |text| View.element("words", [], [Text(text)])

row_of : U64 -> View({})
row_of = |look| {
	parts = [["a", "b", "c"], ["c", "a", "b"], ["b", "a"], ["d", "c"], [], ["c", "b", "a", "d"]].get(look % 6) ?? []
	attrs = if (look % 5 == 0) [] else [("look", look.to_str())]
	kids = View.keyed(parts, |part| part, words)
	if (look % 2 == 0) View.hearing("row", attrs, [View.tap("action", {})], kids) else View.element("row", attrs, kids)
}
