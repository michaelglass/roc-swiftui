## Nothing: the UI generator (UiGen.roc) is a glue spec, and `roc glue` needs a platform to
## read.
platform ""
	requires {
		none : U64 -> U64
	}
	exposes []
	packages {}
	provides {
		"roc_none": none_for_host,
	}
	targets: {
		arm64mac: {
			inputs: [app],
			output: Archive,
		},
	}

none_for_host : U64 -> U64
none_for_host = |x| none(x)
