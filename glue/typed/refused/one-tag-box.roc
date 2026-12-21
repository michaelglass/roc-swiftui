## A platform whose only provided function returns a union of one tag with a box payload
## (roc-lang/roc#13569's other shape): the glue must refuse the box there by name, not
## name the boxed type as the union's.
platform ""
	requires {
		boxed : U64 -> [Boxed(Box(Str))]
	}
	exposes []
	packages {}
	provides {
		"roc_boxed": boxed_for_host,
	}
	targets: {
		arm64mac: {
			inputs: [app],
			output: Archive,
		},
	}

boxed_for_host : U64 -> [Boxed(Box(Str))]
boxed_for_host = |n| boxed(n)
