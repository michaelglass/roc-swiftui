import view.View

## Whether two lazy parts of a view (`View.lazy`) are drawn from the same data: the host compares their
## memory. While the one drawn before is held, nothing it reaches can be freed or changed in place, so the
## same memory is the same data. The host hands both back, since only Roc can free them.
Same := [].{
	memory! : Box({ run : {} -> View(msg) }), Box({ run : {} -> View(msg) }) => View.Compared(msg)
}
