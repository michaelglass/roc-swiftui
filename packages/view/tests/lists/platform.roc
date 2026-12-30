## The random lists' platform: two views and Roc's own patches between them, for the harness to
## hold the C diff against.
platform ""
	requires {
		drawn : List(U64) -> View({}),
		parted : U64, List({ key : U64, codes : List(U64) }) -> View({})
	}
	exposes [Same]
	packages {
		view: "../../roc/main.roc",
	}
	provides {
		"roc_pair": pair_for_host,
		"roc_pair_drop": pair_drop_for_host,
		"roc_parts_anew": parts_anew_for_host,
		"roc_parts_drop": parts_drop_for_host,
		"roc_parts_start": parts_start_for_host,
		"roc_parts_turn": parts_turn_for_host!,
	}
	hosted {
		"roc_same_memory": Same.memory!,
	}
	targets: {
		arm64mac: {
			inputs: [app],
			output: Archive,
		},
	}

import Same
import view.View

## Two views, each as it is first drawn, and the patches from the first to the second.
Pair := { old : View({}), new : View({}), old_mount : List(U8), new_mount : List(U8), patches : List(U8) }

## The views of `old` and `new`, with Roc's patches.
pair_for_host : List(U64), List(U64) -> Pair
pair_for_host = |old, new| {
	a = drawn(old)
	b = drawn(new)
	{ old: a, new: b, old_mount: View.mount(a), new_mount: View.mount(b), patches: View.diff(a, b) }
}

## The pair, given back: only Roc can free its handlers.
pair_drop_for_host : Pair -> {}
pair_drop_for_host = |_pair| {}

Model : { count : U64, groups : List({ key : U64, codes : List(U64) }) }

## The screen of lazy parts between turns.
Held : Box({ model : Model, drawn : View.Drawn({}) })

## What happens to that screen: a count, or a change to its groups (`at` and `to` are indexes; a code is a
## row's, as `drawn` has it).
Event := [Counted, Moved({ at : U64, to : U64 }), Gone({ at : U64 }), Come({ at : U64, key : U64, codes : List(U64) }), Grown({ at : U64, code : U64 })]

## A turn of it: what to hold, the patches, and how many parts have been drawn since it started.
Parts := { held : Held, patches : List(U8), drawings : U64 }

## The same screen mounted anew, with no lazy part.
Anew := { held : Held, mount : List(U8) }

parts : Model, View.Drawn({}), List(U8) -> Parts
parts = |model, drawn, patches| {
	held: Box.box({ model, drawn }),
	patches,
	drawings: drawn.drawings(),
}

parts_start_for_host : List(U64) -> Parts
parts_start_for_host = |codes| {
	model = { count: 0, groups: [{ key: 1, codes }] }
	first = View.Drawn.first(parted(model.count, model.groups))
	parts(model, first, first.mounted())
}

parts_turn_for_host! : Held, Event => Parts
parts_turn_for_host! = |held, change| {
	{ model, drawn: old } = Box.unbox(held)
	next = changed(model, change)
	{ drawn, patches } = old.turn!(parted(next.count, next.groups), Same.memory!)
	parts(next, drawn, patches)
}

parts_anew_for_host : Held -> Anew
parts_anew_for_host = |held| {
	{ model, .. } = Box.unbox(held)
	{ held, mount: View.mount(View.whole(parted(model.count, model.groups))) }
}

changed : Model, Event -> Model
changed = |model, change| {
	groups = model.groups
	put = |into, at, group| into.take_first(at).append(group).concat(into.drop_first(at))
	match change {
		Counted => { ..model, count: model.count + 1 }
		Moved({ at, to }) =>
			match groups.get(at) {
				Ok(group) => { ..model, groups: put(groups.drop_at(at), to, group) }
				Err(_) => model
			}
		Gone({ at }) => { ..model, groups: groups.drop_at(at) }
		Come({ at, key, codes }) => { ..model, groups: put(groups, at, { key, codes }) }
		Grown({ at, code }) => { ..model, groups: groups.map_with_index(|group, i| if (i == at) { ..group, codes: group.codes.append(code) } else group) }
	}
}

parts_drop_for_host : Held -> {}
parts_drop_for_host = |_held| {}
