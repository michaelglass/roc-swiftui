## A platform whose union has a tag `SameMemory`, whose Swift case would be the memo input's
## `sameMemory`: the glue must fail, naming it.
platform ""
	requires {
		take : [SameMemory, Moved] -> U64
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

take_for_host : [SameMemory, Moved] -> U64
take_for_host = |x| take(x)
