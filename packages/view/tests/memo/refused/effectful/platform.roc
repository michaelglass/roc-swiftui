## A platform whose app gives `Memo.of` (from the package, packages/view/roc/Memo.roc) an
## effectful function: `roc check` must refuse it.
platform ""
	requires {
		chart : Memo(Str, Str, U64)
	}
	exposes [Host]
	packages {
		view: "../../../../roc/main.roc",
	}
	provides {
		"roc_answer": answer_for_host,
	}
	hosted {
		"roc_count": Host.count!,
	}
	targets: {
		arm64mac: {
			inputs: [app],
			output: Archive,
		},
	}

import Host
import view.Memo

answer_for_host : U64 -> U64
answer_for_host = |n| n
