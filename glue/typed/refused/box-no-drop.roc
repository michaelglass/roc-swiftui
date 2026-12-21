## A platform that hands the host a box of a named record and takes it back only to read it:
## nothing frees one the host drops, so the glue must refuse.
platform ""
	requires {
		count : Box(Tagged(U64)) -> U64,
		start : U64 -> Box(Tagged(U64))
	}
	exposes [Tagged]
	packages {}
	provides {
		"roc_count": count_for_host,
		"roc_start": start_for_host,
	}
	targets: {
		arm64mac: {
			inputs: [app],
			output: Archive,
		},
	}

import Tagged

start_for_host : U64 -> Box(Tagged(U64))
start_for_host = |n| start(n)

count_for_host : Box(Tagged(U64)) -> U64
count_for_host = |kept| count(kept)
