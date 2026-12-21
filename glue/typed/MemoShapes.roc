## A memo input of every shape `sameMemory` compares: a number, a tag union with a payload,
## a small and a large `Str`, a `List`, a `Box` and a nested record holding a list.
MemoShapes := {
	n : I64,
	flag : [Off, On(U32)],
	small : Str,
	large : Str,
	items : List(U64),
	boxed : Box(Str),
	nested : { inner : List(Str) },
}
