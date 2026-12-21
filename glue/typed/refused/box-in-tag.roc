## A platform whose only provided function takes a tag union with a box payload: the glue must refuse the box there by name.
platform ""
	requires {
		take : [Has(Box(Str)), Hasnt] -> U64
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

take_for_host : [Has(Box(Str)), Hasnt] -> U64
take_for_host = |x| take(x)
