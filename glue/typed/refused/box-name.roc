## A platform that holds a named record boxed in one signature and reads it by value in
## another: the box's Swift type would take the name the value's has, so the glue must refuse.
platform ""
	requires {
		take : Box(Tagged(U64)), Tagged(U64) -> U64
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

take_for_host : Box(Tagged(U64)), Tagged(U64) -> U64
take_for_host = |a, b| take(a, b)
