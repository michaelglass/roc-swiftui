## A platform whose only provided function takes a `Set`: the glue must refuse it by name.
platform ""
	requires {
		take : Set(Str) -> U64
	}
	exposes []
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

take_for_host : Set(Str) -> U64
take_for_host = |x| take(x)
