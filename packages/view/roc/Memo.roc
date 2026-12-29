## The platform's memo. A screen declares the data it is drawn with that costs to make: what it
## is made from (`select`, a part of what the screen is shown with) and how (`made`, a function
## of only that part). The platform makes it when the screen shows and that part moved, keeps it
## otherwise (behind too), and hands it to the screen's view. None of it is in the app's model.
##
## Whether the part moved is told by its memory, not by its value: the host holds the part the
## data was last made from (`MemoSlot`) and compares the new part's memory with it, field by
## field (the glue's `sameMemory`). While the old part is held, nothing it reaches can be freed
## or changed in place, so equal memory is the same value. Unequal memory may still be an equal
## value, made again for nothing. A debug build (`Checking`) makes it again when told `Same`
## and stops if what it makes differs.
Memo(source, input, out) :: { select : source -> input, made : input -> out }.{

	## The memo of `made`, over the part of the source `select` picks. Declare it once, beside
	## the screen's view, as a top-level value, so `made` captures nothing that changes.
	##
	## `select` picks a part the source holds (a field, or a record or tuple of fields): one
	## that builds a new value (a `map`, a `filter`, a `concat`) moves every turn, and a debug
	## build stops on the first showing.
	##
	## `made` must be pure. Roc refuses an effectful one, with this message:
	##
	## ```
	## The second argument being passed to this function has the wrong type.
	##
	## chart = Memo.of(|source| source, made!)
	##                                  ^^^^^
	##
	## This argument has the type:
	##
	##     Str => U64
	##
	## But the function needs the second argument to be:
	##
	##     Str -> U64
	##
	## Hint: This function is effectful, but a pure function is expected.
	## ```
	of : (source -> input), (input -> out) -> Memo(source, input, out)
	of = |select, made| { select, made }

	# The platform's own; the app declares a memo and never calls these.

	## The part of `source` the memo is made from, for the host to hold and compare.
	input : Memo(source, input, out), source -> input
	input = |memo, source| (memo.select)(source)

	## What the screen is drawn with: kept if the host found the part unmoved, else made from
	## `source` now. Checking, it is made again when kept, and the app stops if that differs:
	## the part's memory did not move, but what it makes did.
	now : Memo(source, input, out), Memo.Kept(out), source, Memo.Moved, Memo.Checking -> out where [out.is_eq : out, out -> Bool]
	now = |memo, kept, source, moved, checking|
		match (kept, moved) {
			(Made(out), Same) =>
				match checking {
					Trusting => out
					Checking(name) => if ((memo.made)((memo.select)(source)) == out) out else crash "memo ${name}: its input's memory did not move, but what it makes did"
				}
			(Made(_), Moved) | (Unmade, _) => (memo.made)((memo.select)(source))
		}

	## For the debug builds' count of wasted makes, what a turn did with the data `now` handed
	## it, `out`: kept it, made it, or made what was kept already (`Wasted`, counted per memo by
	## the host: a selector that picks more than `made` reads moves for nothing). Trusting,
	## nothing is checked.
	turned : Memo.Kept(out), out, Memo.Moved, Memo.Checking -> Memo.Turned where [out.is_eq : out, out -> Bool]
	turned = |kept, out, moved, checking|
		match (checking, kept, moved) {
			(Trusting, _, _) => Unchecked
			(Checking(_), Made(_), Same) => Kept
			(Checking(_), Unmade, _) => Made
			(Checking(_), Made(before), Moved) => if (before == out) Wasted else Made
		}

	## What the platform keeps of a memo between turns, the screen shown or behind.
	Kept(out) : [Unmade, Made(out)]

	## Whether the part a memo is made from moved since it was last made, as the host found it.
	Moved := [Same, Moved].{
		is_eq : _
	}

	## Whether the debug checks run, fixed at start: `Checking` in debug builds, with the memo's
	## name for the messages (the platform entry that owns the memo gives it), `Trusting` in
	## release.
	Checking := [Trusting, Checking(Str)]

	## What a turn did with a memo's data, for the debug builds' count of wasted makes (`turned`).
	Turned := [Unchecked, Kept, Made, Wasted].{
		is_eq : _
	}
}

# `now` makes from the part `select` picks; keeps what was made while the host says the part
# is the same; makes again when it moved; and a debug build agrees when kept honestly.
expect {
	memo = Memo.of(|(xs, _)| xs, |xs| List.len(xs))
	checking = Checking("lengths")
	first = memo.now(Unmade, ([1, 2], "a"), Moved, checking)
	kept = memo.now(Made(first), ([1, 2], "b"), Same, checking)
	moved = memo.now(Made(first), ([1, 2, 3], "b"), Moved, Trusting)
	trusted = memo.now(Made(first), ([1, 2, 3], "b"), Same, Trusting)
	first == 2 and kept == 2 and moved == 3 and trusted == 2 and memo.input(([7], "c")) == [7]
}

# The count of wasted makes finds a `Moved` turn that made what was kept, and nothing else.
expect {
	checking = Checking("lengths")
	[
		Memo.turned(Made(2), 2, Moved, checking),
		Memo.turned(Made(2), 3, Moved, checking),
		Memo.turned(Unmade, 2, Moved, checking),
		Memo.turned(Made(2), 2, Same, checking),
		Memo.turned(Made(2), 2, Moved, Trusting),
	]
		== [Wasted, Made, Made, Kept, Unchecked]
}
