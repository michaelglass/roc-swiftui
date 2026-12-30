## A platform with a hosted function that takes a box and hands nothing back: the glue must refuse it by name.
platform ""
	requires {
		take : U64 -> U64
	}
	exposes [HostKept]
	packages {}
	provides {
		"roc_take": take_for_host,
	}
	hosted {
		"roc_hosted_hold": HostKept.hold!,
	}
	targets: {
		arm64mac: {
			inputs: [app],
			output: Archive,
		},
	}

import HostKept

take_for_host : U64 -> U64
take_for_host = |x| take(x)
