## The example's one screen: a label, and the numbers it shows the sum of. It sits beside the
## platform because a platform names only types from its own directory.
Screen := [].{

	## What the screen is drawn from: a label no memo reads, and the numbers the sum is made from.
	Model : { label : Str, numbers : List(U64) }
}
