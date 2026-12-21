## A platform whose only provided function takes a `Dict`: the glue must refuse it by name.
platform ""
	requires {
		take : Dict(Str, U64) -> U64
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

take_for_host : Dict(Str, U64) -> U64
take_for_host = |x| take(x)
