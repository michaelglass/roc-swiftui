## A platform that holds a generic named record boxed at two instantiations: one Swift type,
## `Tagged`, could not keep the two apart, so the glue must refuse.
platform ""
	requires {
		take : Box(Tagged(U64)), Box(Tagged(Str)) -> U64
	}
	exposes [Tagged]
	packages {}
	provides {
		"roc_take": take_for_host,
	}
	targets: {
		arm64mac: {
			inputs: [app],
			output: Archive,
		},
	}

import Tagged

take_for_host : Box(Tagged(U64)), Box(Tagged(Str)) -> U64
take_for_host = |a, b| take(a, b)
