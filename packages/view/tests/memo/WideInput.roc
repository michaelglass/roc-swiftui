## A memo input of a number, a tag, a small and a large `Str`, a `List` and a `Box`: each moved
## alone must move: the host compares the whole input.
WideInput := {
	n : I64,
	tag : [Off, On(U32)],
	small : Str,
	large : Str,
	items : List(U64),
	boxed : Box(Str),
}
