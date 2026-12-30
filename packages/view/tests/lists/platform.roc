## The random lists' platform: two views and Roc's own patches between them, for the harness to
## hold the C diff against.
platform ""
	requires {
		drawn : List(U64) -> View({})
	}
	exposes []
	packages {
		view: "../../roc/main.roc",
	}
	provides {
		"roc_pair": pair_for_host,
		"roc_pair_drop": pair_drop_for_host,
	}
	targets: {
		arm64mac: {
			inputs: [app],
			output: Archive,
		},
	}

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
