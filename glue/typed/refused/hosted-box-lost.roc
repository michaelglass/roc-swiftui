## A platform with a hosted function that takes two boxes and hands back one: the glue must refuse it by name.
platform ""
	requires {
		take : U64 -> U64
	}
	exposes [HostLost]
	packages {}
	provides {
		"roc_take": take_for_host,
	}
	hosted {
		"roc_hosted_hold": HostLost.hold!,
	}
	targets: {
		arm64mac: {
			inputs: [app],
			output: Archive,
		},
	}

import HostLost

take_for_host : U64 -> U64
take_for_host = |x| take(x)
