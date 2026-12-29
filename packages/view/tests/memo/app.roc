## The memo fixture's app: what a screen's author writes. Each memo is a top-level value, so
## `made` captures nothing. The sum's `made` says each time it runs (`dbg`, harmless in a memo),
## for the tests to count its makes.
app [mapped, sum, view, wide] { pf: platform "./platform.roc", view: "../../roc/main.roc" }

import pf.Screens
import pf.WideInput
import view.Memo

## The sum of the screen's list.
sum : Memo(Screens.Model, List(U64), U64)
sum = Memo.of(|s| s.items, |items| made_sum(items))

## The same sum, its selector building a new list each turn: a debug build stops.
mapped : Memo(Screens.Model, List(U64), U64)
mapped = Memo.of(|s| s.items.map(|n| n), |items| made_sum(items))

## The wide screen's memo: its whole input, a record of every shape.
wide : Memo(Screens.WideModel, WideInput, U64)
wide = Memo.of(|s| s.wide, |w| w.items.len())

## The sum screen's view, handed the memo's data.
view : Screens.Model, U64 -> Screens.Drawn
view = |model, total| { label: model.label, total }

made_sum : List(U64) -> U64
made_sum = |items| {
	dbg Made
	List.sum(items)
}
