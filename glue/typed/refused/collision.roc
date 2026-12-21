## A platform whose two provided functions take different anonymous records that the
## naming rule gives one name (the symbols `roc_foo_bar` and `roc_foo__bar` both give
## `FooBar`): the glue must fail, naming both, rather than emit code that does not compile.
platform ""
	requires {
		foo__bar : { b : Str } -> U64,
		foo_bar : { a : U64 } -> U64
	}
	exposes []
	packages {}
	provides {
		"roc_foo__bar": foo__bar_for_host,
		"roc_foo_bar": foo_bar_for_host,
	}
	targets: {
		arm64mac: {
			inputs: [app],
			output: Archive,
		},
	}

foo_bar_for_host : { a : U64 } -> U64
foo_bar_for_host = |x| foo_bar(x)

foo__bar_for_host : { b : Str } -> U64
foo__bar_for_host = |x| foo__bar(x)
