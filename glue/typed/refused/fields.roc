## A platform whose record has two fields with one Swift name (`aB` and `a_b` are both
## `aB`): the glue must fail, naming both.
platform ""
	requires {
		take : { a_b : U64, aB : U64 } -> U64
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

take_for_host : { a_b : U64, aB : U64 } -> U64
take_for_host = |x| take(x)
