## A record in declared order: the unnamed `_` field makes the compiler keep the
## fields as written and insert C-style padding, so the header's padding members,
## its trailing padding and a zero-sized member (`z`) are all exercised.
Padded := {
	a : U8,
	_ : U16,
	d : Dec,
	b : U8,
	z : {},
}
