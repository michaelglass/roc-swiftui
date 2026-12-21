## A platform with a hosted function that takes a record holding a box: the glue must refuse it by name.
platform ""
	requires {
		take : U64 -> U64
	}
	exposes [HostBox]
	packages {}
	provides {
		"roc_take": take_for_host,
	}
	hosted {
		"roc_hosted_hold": HostBox.hold!,
	}
	targets: {
		arm64mac: {
			inputs: [app],
			output: Archive,
		},
	}

import HostBox

take_for_host : U64 -> U64
take_for_host = |x| take(x)
