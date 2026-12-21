## A platform whose provided `roc_bar_view` is `Roc.barView` in Swift, which is also the
## view variant of `roc_bar`: the glue must fail, naming both.
platform ""
	requires {
		bar : Str -> Str,
		bar_view : Str -> Str
	}
	exposes []
	packages {}
	provides {
		"roc_bar": bar_for_host,
		"roc_bar_view": bar_view_for_host,
	}
	targets: {
		arm64mac: {
			inputs: [app],
			output: Archive,
		},
	}

bar_for_host : Str -> Str
bar_for_host = |s| bar(s)

bar_view_for_host : Str -> Str
bar_view_for_host = |s| bar_view(s)
