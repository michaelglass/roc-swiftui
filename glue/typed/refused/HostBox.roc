## A hosted function that takes a record holding an opaque box.
HostBox := [].{

	## Would hand the host a box it has no way to give back.
	hold! : { count : U64, held : Box(Str) } => {}
}
