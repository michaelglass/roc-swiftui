## A platform whose record `Foo` (the argument of `roc_foo`) has a field `view` holding an
## anonymous record, named `Foo.View`: the name of the view the glue declares for `Foo`. The
## glue must fail, naming both, rather than emit two Swift types of one name.
platform ""
	requires {
		foo! : { view : { b : Str } } => {}
	}
	exposes []
	packages {}
	provides {
		"roc_foo": foo_for_host!,
	}
	targets: {
		arm64mac: {
			inputs: [app],
			output: Archive,
		},
	}

foo_for_host! : { view : { b : Str } } => {}
foo_for_host! = |x| foo!(x)
