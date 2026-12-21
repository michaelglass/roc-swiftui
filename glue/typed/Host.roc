## The fixture platform's hosted functions: the Swift harness implements each one in its
## `RocHosted` conformance.
Host := [].{

	## The host's greeting for `name`.
	# readme: greet
	greet! : Str => Str
	# readme: end

	## Hands the host a record and a count to keep.
	keep! : { name : Str, kind : [Plain, Labeled(Str)] }, U64 => {}

	## The host's bytes for `bytes`.
	reversed! : List(U8) => List(U8)
}
