## A platform whose only provided function returns a `Try` with a `Str` error: Swift's
## `Result` needs an error type that conforms to `Error`, which the glue declares only for
## records, tuples and tag unions, so it must refuse this one, naming the `Try`.
platform ""
	requires {
		take : U64 -> Try(U64, Str)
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

take_for_host : U64 -> Try(U64, Str)
take_for_host = |x| take(x)
