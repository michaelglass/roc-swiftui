app [answer, attempt, bytes, call_bytes!, call_greet!, call_matched!, color, dup, extremes, forest, greet_keep!, held_all_order, held_drop, held_many, held_maybe, held_name, held_start, held_step, held_try, kept_count, kept_drop, kept_start, kinded, labelled_drop, labelled_split, lookup, marked, memo_fixture, memo_fixture_copied, memo_fixture_small_built, memo_float, memo_paired, memo_shown, memo_taken, mixed, nested, numbers, only, padded, pair, scalars, shape, shared, stash!, tail, tail_words, text, tree, trimmed, unit_in, words] { pf: platform "./platform.roc" }

import pf.Answer
import pf.Frame
import pf.Held
import pf.Kept
import pf.Labelled
import pf.Host
import pf.MemoShapes
import pf.Padded
import pf.Tree

bytes : List(U8) -> List(U8)
bytes = |b| b.append(42)

scalars : { b : Bool, i8 : I8, u16 : U16, i32 : I32, u64 : U64, i64 : I64, d : Dec, f : F64 } -> { b : Bool, i8 : I8, u16 : U16, i32 : I32, u64 : U64, i64 : I64, d : Dec, f : F64 }
scalars = |r| { b: !r.b, i8: r.i8 + 1, u16: r.u16 + 1, i32: r.i32 + 1, u64: r.u64 + 1, i64: r.i64 + 1, d: r.d + 1.5, f: r.f + 1.5 }

pair : (U64, Str) -> (Str, U64)
pair = |(n, s)| (s, n)

padded : Padded -> Padded
padded = |p| p

text : Str -> Str
text = |s| Str.concat(s, "!")

## An argument of nothing: the C symbol takes no parameter, nor does the Swift function.
unit_in : {} -> Str
unit_in = |{}| "nothing in"

words : List(Str) -> List(Str)
words = |l| l.append("added")

numbers : List(U64) -> List(U64)
numbers = |l| l.map(|n| n * 2)

tail : List(U64) -> List(U64)
tail = |l| l.drop_first(1)

tail_words : List(Str) -> List(Str)
tail_words = |l| l.drop_first(1)

nested : { entry : { default : U64, int : Str }, decs : List(Dec), items : List((Str, Dec)), self : Bool } -> { entry : { default : U64, int : Str }, decs : List(Dec), items : List((Str, Dec)), self : Bool }
nested = |r| { entry: { default: r.entry.default + 1, int: Str.concat(r.entry.int, "?") }, decs: r.decs.map(|d| d * 2), items: r.items, self: !r.self }

trimmed : Str -> Str
trimmed = |s| s.trim()

## Turns `Empty` into `Full` and back.
marked : [Empty({}), Full(Str)] -> [Empty({}), Full(Str)]
marked = |m|
	match m {
		Empty({}) => Full("was empty")
		Full(_) => Empty({})
	}

## Hands the numbers back as they came, to round-trip each type's extremes.
extremes : { d : Dec, ds : List(Dec), i64 : I64, u64 : U64 } -> { d : Dec, ds : List(Dec), i64 : I64, u64 : U64 }
extremes = |r| r

## Doubles the money, or swaps the words and counts them.
mixed : [Money(Dec), Words(Str, Str, U64)] -> [Money(Dec), Words(Str, Str, U64)]
mixed = |m|
	match m {
		Money(d) => Money(d * 2)
		Words(a, b, n) => Words(b, a, n + 1)
	}

## Swaps the record in the field with the one in the tag (a `Hasnt` takes the field's).
shared : { field : { x : Str, y : U64 }, tag : [Has({ x : Str, y : U64 }), Hasnt] } -> { field : { x : Str, y : U64 }, tag : [Has({ x : Str, y : U64 }), Hasnt] }
shared = |r|
	match r.tag {
		Has(inner) => { field: inner, tag: Has(r.field) }
		Hasnt => { field: r.field, tag: Has(r.field) }
	}

shape : [Plain, One(Str), Two(U64, Str), Labeled({ a : Str, b : List(Str) })] -> [Plain, One(Str), Two(U64, Str), Labeled({ a : Str, b : List(Str) })]
shape = |s| s

color : [Red, Green, Blue] -> [Red, Green, Blue]
color = |c| c

## Swaps every node's children.
tree : Tree -> Tree
tree = |t|
	match t {
		Leaf(s) => Leaf(s)
		Node(l, r) => Node(tree(r), tree(l))
	}

## Drops the first tree: a seamless slice of refcounted elements.
forest : List(Tree) -> List(Tree)
forest = |l| l.drop_first(1)

attempt : U64 -> Try(Str, [TooBig(U64), Zero])
attempt = |n| if (n == 0) Err(Zero) else if (n >= 10) Err(TooBig(n)) else Ok(n.to_str())

## A union of one tag: no discriminant, just its payload.
only : [Only(Str, U64)] -> [Only(Str, U64)]
only = |Only(s, n)| Only(Str.concat(s, "!"), n + 1)

## A union of one tag holding a list of named records: one frame per window.
answer : List(U64) -> Answer
answer = |windows| Frames(windows.map(|window| { window: window }))

## Calls the hosted `reversed!` and appends 0.
call_bytes! : List(U8) => List(U8)
call_bytes! = |b| Host.reversed!(b).append(0)

## Calls the hosted `greet` and appends "?".
call_greet! : Str => Str
call_greet! = |name| Str.concat(Host.greet!(name), "?")

## A tag union in a record field.
kinded : { name : Str, kind : [Plain, Labeled(Str)] } -> { name : Str, kind : [Plain, Labeled(Str)] }
kinded = |r|
	match r.kind {
		Plain => { name: Str.concat(r.name, "!"), kind: Labeled(r.name) }
		Labeled(l) => { name: l, kind: Plain }
	}

## A `Try` of a record, with a tag-union error.
lookup : U64 -> Try({ a : Str, b : U64 }, [Bad(Str), Missing])
lookup = |n| if (n == 0) Err(Missing) else if (n >= 10) Err(Bad(n.to_str())) else Ok({ a: n.to_str(), b: n * 2 })

## Both children are the same tree: one box with a refcount of two.
dup : Tree -> Tree
dup = |t| Node(t, t)

## Calls the hosted `greet` and appends the name, which Roc still holds after the call.
greet_keep! : Str => Str
greet_keep! = |name| Str.concat(Host.greet!(name), name)

## Passes the record and count on to the hosted `keep!`, the count doubled.
stash! : { name : Str, kind : [Plain, Labeled(Str)] }, U64 => {}
stash! = |r, n| Host.keep!(r, n * 2)

held_start : Str -> { count : U64, held : Box(Held), log : List(U8) }
held_start = |name| { count: 0, held: Box.box({ name, steps: [] }), log: name.to_utf8() }

held_step : Box(Held), U8 -> { count : U64, held : Box(Held), log : List(U8) }
held_step = |boxed, byte| {
	held = Box.unbox(boxed)
	steps = held.steps.append(byte)
	{ count: steps.len(), held: Box.box({ ..held, steps }), log: steps }
}

labelled_split : Str -> { held : Box({ labelled : Labelled(U64) }), plain : Labelled(Str) }
labelled_split = |label| { held: Box.box({ labelled: { label, value: label.count_utf8_bytes() } }), plain: { label, value: label.concat("!") } }

labelled_drop : Box({ labelled : Labelled(U64) }) -> {}
labelled_drop = |_| {}

held_drop : Box(Held) -> {}
held_drop = |_| {}

## Three boxes in a list, each with its place: the host holds the list as a `RocMoving`.
held_many : Str -> { helds : List({ held : Box(Held), index : U64 }) }
held_many = |name| { helds: [0, 1, 2].map(|index| { held: Box.box({ name, steps: [] }), index }) }

## The list given back whole, its places in the order it came: the host made it, consuming each.
held_all_order : { helds : List({ held : Box(Held), index : U64 }) } -> Str
held_all_order = |many| Str.join_with(many.helds.map(|one| one.index.to_str()), ",")

## Reads a box the host lends (`Roc.heldName(lending:)`): the host keeps its own reference.
held_name : Box(Held) -> Str
held_name = |boxed| Box.unbox(boxed).name

held_maybe : Str -> [Has({ count : U64, held : Box(Held) }), Hasnt]
held_maybe = |name| Has({ count: 0, held: Box.box({ name, steps: [] }) })

held_try : Str -> Try({ count : U64, held : Box(Held) }, [Oops, Worse])
held_try = |name| Ok({ count: 0, held: Box.box({ name, steps: [] }) })

## A box of another named record, returned bare: the host holds it as `Kept.Tally`.
kept_start : U64 -> Box(Kept.Tally)
kept_start = |count| Box.box({ count: count })

## Reads a box the host lends (`Roc.keptCount(lending:)`).
kept_count : Box(Kept.Tally) -> U64
kept_count = |kept| Box.unbox(kept).count

kept_drop : Box(Kept.Tally) -> {}
kept_drop = |_| {}

## The memo fixture's input: field `which` moved alone. 0 moves nothing; 1 to 7 move the
## fields in field-name order (`boxed`, `flag`'s tag, `items`, `large`, `n`, `nested`,
## `small`); 8 moves `flag`'s payload but not its tag. Each heap value is a top-level constant
## (static data, at one address), and each field is chosen at run time, so two calls share the
## memory of every field but the one moved. (A whole record per `which` would be folded into
## one constant of its own, every field at a new address.)
memo_fixture : U8 -> MemoShapes
memo_fixture = |which| {
	n: if (which == 5) 2 else 1,
	flag: if (which == 2) Off else if (which == 8) On(8) else On(7),
	small: if (which == 7) "smalt" else "small",
	large: if (which == 4) memo_large_moved else memo_large,
	items: if (which == 3) memo_items_moved else memo_items,
	boxed: if (which == 1) memo_boxed_moved else memo_boxed,
	nested: if (which == 6) { inner: memo_inner_moved } else { inner: memo_inner },
}

memo_large : Str
memo_large = "a large string, longer than twenty-three bytes"

memo_large_moved : Str
memo_large_moved = "another large string, longer than twenty-three bytes"

memo_items : List(U64)
memo_items = [1, 2, 3]

memo_items_moved : List(U64)
memo_items_moved = [1, 2, 4]

memo_boxed : Box(Str)
memo_boxed = Box.box("a boxed string, longer than twenty-three bytes")

memo_boxed_moved : Box(Str)
memo_boxed_moved = Box.box("another boxed string, longer than twenty-three bytes")

memo_inner : List(Str)
memo_inner = ["inner", "a large inner string, longer than twenty-three bytes"]

memo_inner_moved : List(Str)
memo_inner_moved = ["inner"]

## `memo_fixture(which)` with every heap value made again at run time: an equal value at new
## addresses.
memo_fixture_copied : U8 -> MemoShapes
memo_fixture_copied = |which| {
	m = memo_fixture(which)
	{ ..m, large: Str.concat(m.large, ""), items: m.items.map(|i| i), boxed: Box.box(Str.concat(Box.unbox(m.boxed), "")), nested: { inner: m.nested.inner.map(|s| s) } }
}

## A memo input only inside the case that has one: `Hidden` for no text, else `memo_fixture(0)`
## with `large` as its large string (the host's, so on the heap). Its `RocOwned` opens into
## `cases()`.
memo_shown : Str -> [Hidden, Shown(MemoShapes)]
memo_shown = |large|
	if large.is_empty() {
		Hidden
	} else {
		m = memo_fixture(0)
		Shown({ ..m, large })
	}

## A union that only goes into Roc: no `…Owned` variant returns it, so it has no `cases()`.
memo_taken : [Gone, Here(MemoShapes)] -> U8
memo_taken = |taken|
	match taken {
		Gone => 0
		Here(_) => 1
	}

## A union with a tag of two payloads: held whole, but with no `cases()`.
memo_paired : U8 -> [Alone(MemoShapes), Paired(MemoShapes, MemoShapes)]
memo_paired = |which| if (which == 0) Alone(memo_fixture(0)) else Paired(memo_fixture(0), memo_fixture(1))

## `memo_fixture(0)` with its small string, "small", built at run time a second way (`how`):
## 0 joins two strings, 1 trims a longer one, 2 drops the end of a large one. Each shows
## whether the same text is the same memory: Roc may leave the bytes after a small string's
## text unset, or keep a short text in a large string's form. (`how` is never a field's
## `which`, so nothing else moves, and every piece depends on it, so none is folded into a
## constant.)
memo_fixture_small_built : U8 -> MemoShapes
memo_fixture_small_built = |how| {
	small =
		if how == 0 {
			Str.concat("sma", Str.repeat("l", how.to_u64() + 2))
		} else if how == 1 {
			Str.concat(Str.repeat(" ", how.to_u64()), "small").trim()
		} else {
			Str.concat("small", Str.repeat("x", how.to_u64() * 20)).drop_suffix(Str.repeat("x", 40))
		}
	{ ..memo_fixture(how + 100), small }
}

## An `F64` as it came, to compare its bits (`0.0` and `-0.0` are equal numbers).
memo_float : F64 -> { f : F64 }
memo_float = |f| { f: f }

## A box beside itself, then beside another that holds the same words, each read after it came back.
call_matched! : Str => Str
call_matched! = |s| {
	box = Box.box({ words: s })
	itself = Host.matched!(box, box)
	another = Host.matched!(itself.one, Box.box({ words: s }))
	said = |alike| if (alike) "one" else "two"
	"${said(itself.alike)} ${Box.unbox(itself.other).words} ${said(another.alike)} ${Box.unbox(another.one).words} ${Box.unbox(another.other).words}"
}
