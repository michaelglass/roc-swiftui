## The memo fixture's app types: a screen whose
## model holds a list alone, shown or behind, and a screen whose memo input is a record of every
## shape the host compares. They sit beside the platform because a platform names only types
## from its own directory.
import WideInput

Screens := [].{

	## The sum screen's model: the list its memo sums, a label no memo reads, and whether the
	## screen shows.
	Model : { items : List(U64), label : Str, shown : Screens.Shown }

	## Whether the sum screen shows.
	Shown := [Front, Behind]

	## What the sum screen hears.
	Event := [
		## The screen comes forward.
		Show,

		## The screen goes behind.
		Hide,

		## A pick: the label changes, the list does not.
		Pick,

		## The list's element at `index` set to `value` (`List.set`, in place if the list is
		## held alone).
		SetAt({ index : U64, value : U64 }),

		## A number appended to the list.
		Push(U64),
	]

	## What the sum screen draws: its label and the memo's data.
	Drawn := { label : Str, total : U64 }

	## The wide screen's model: its input, always shown.
	WideModel : { wide : WideInput }

	## The sum screen's first model, holding `items`, behind. The host hands the list over, so it
	## is on the heap and the model holds it alone (a literal would be static data, which `set`
	## copies, and Roc folds a list built from constants into one).
	start : List(U64) -> Screens.Model
	start = |items| { items, label: "first", shown: Behind }

	## The sum screen after `event`.
	update : Screens.Model, Screens.Event -> Screens.Model
	update = |model, event|
		match event {
			Show => { ..model, shown: Front }
			Hide => { ..model, shown: Behind }
			Pick => { ..model, label: Str.concat(model.label, "!") }
			SetAt({ index, value }) => {
				# Taken apart first, so the list's only reference is `items` and `set` works in place.
				{ items, label, shown } = model
				{ items: items.set(index, value) ?? crash "fixture: no element at the index set", label, shown }
			}
			Push(n) => { ..model, items: model.items.append(n) }
		}

	## The wide screen's first model, every field from a top-level constant.
	wide_start : Screens.WideModel
	wide_start = { wide: { n: 1, tag: On(7), small: "small", large: wide_large, items: wide_items, boxed: Box.box(wide_large) } }

	## The wide screen with field `which` moved alone (in field-name order: 0 boxed, 1 items,
	## 2 large, 3 n, 4 small, 5 tag).
	wide_moved : Screens.WideModel, U8 -> Screens.WideModel
	wide_moved = |model, which| {
		w = model.wide
		moved =
			if which == 0 {
				{ ..w, boxed: Box.box(Str.concat(wide_large, "?")) }
			} else if which == 1 {
				{ ..w, items: w.items.append(4) }
			} else if which == 2 {
				{ ..w, large: Str.concat(w.large, "?") }
			} else if which == 3 {
				{ ..w, n: w.n + 1 }
			} else if which == 4 {
				{ ..w, small: "smalt" }
			} else {
				{ ..w, tag: Off }
			}
		{ wide: moved }
	}
}

wide_large : Str
wide_large = "a large string, longer than twenty-three bytes"

wide_items : List(U64)
wide_items = [1, 2, 3]
