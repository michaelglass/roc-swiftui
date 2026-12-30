## The typed glue's fixture platform: one provided procedure per supported shape. Each
## round-trips its argument (glue/typed/app.roc) so the Swift harness can compare.
platform ""
	requires {
		answer : List(U64) -> Answer,
		attempt : U64 -> Try(Str, [TooBig(U64), Zero]),
		bytes : List(U8) -> List(U8),
		call_bytes! : List(U8) => List(U8),
		call_greet! : Str => Str,
		call_matched! : Str => Str,
		color : [Red, Green, Blue] -> [Red, Green, Blue],
		dup : Tree -> Tree,
		extremes : { d : Dec, ds : List(Dec), i64 : I64, u64 : U64 } -> { d : Dec, ds : List(Dec), i64 : I64, u64 : U64 },
		forest : List(Tree) -> List(Tree),
		greet_keep! : Str => Str,
		held_all_order : { helds : List({ held : Box(Held), index : U64 }) } -> Str,
		held_drop : Box(Held) -> {},
		held_many : Str -> { helds : List({ held : Box(Held), index : U64 }) },
		held_maybe : Str -> [Has({ count : U64, held : Box(Held) }), Hasnt],
		held_name : Box(Held) -> Str,
		held_start : Str -> { count : U64, held : Box(Held), log : List(U8) },
		held_step : Box(Held), U8 -> { count : U64, held : Box(Held), log : List(U8) },
		held_try : Str -> Try({ count : U64, held : Box(Held) }, [Oops, Worse]),
		kept_count : Box(Kept.Tally) -> U64,
		kept_drop : Box(Kept.Tally) -> {},
		kept_start : U64 -> Box(Kept.Tally),
		kinded : { name : Str, kind : [Plain, Labeled(Str)] } -> { name : Str, kind : [Plain, Labeled(Str)] },
		labelled_drop : Box({ labelled : Labelled(U64) }) -> {},
		labelled_split : Str -> { held : Box({ labelled : Labelled(U64) }), plain : Labelled(Str) },
		lookup : U64 -> Try({ a : Str, b : U64 }, [Bad(Str), Missing]),
		marked : [Empty({}), Full(Str)] -> [Empty({}), Full(Str)],
		memo_fixture : U8 -> MemoShapes,
		memo_fixture_copied : U8 -> MemoShapes,
		memo_fixture_small_built : U8 -> MemoShapes,
		memo_float : F64 -> { f : F64 },
		memo_paired : U8 -> [Alone(MemoShapes), Paired(MemoShapes, MemoShapes)],
		memo_shown : Str -> [Hidden, Shown(MemoShapes)],
		memo_taken : [Gone, Here(MemoShapes)] -> U8,
		mixed : [Money(Dec), Words(Str, Str, U64)] -> [Money(Dec), Words(Str, Str, U64)],
		nested : { entry : { default : U64, int : Str }, decs : List(Dec), items : List((Str, Dec)), self : Bool } -> { entry : { default : U64, int : Str }, decs : List(Dec), items : List((Str, Dec)), self : Bool },
		numbers : List(U64) -> List(U64),
		only : [Only(Str, U64)] -> [Only(Str, U64)],
		padded : Padded -> Padded,
		pair : (U64, Str) -> (Str, U64),
		scalars : { b : Bool, i8 : I8, u16 : U16, i32 : I32, u64 : U64, i64 : I64, d : Dec, f : F64 } -> { b : Bool, i8 : I8, u16 : U16, i32 : I32, u64 : U64, i64 : I64, d : Dec, f : F64 },
		shape : [Plain, One(Str), Two(U64, Str), Labeled({ a : Str, b : List(Str) })] -> [Plain, One(Str), Two(U64, Str), Labeled({ a : Str, b : List(Str) })],
		shared : { field : { x : Str, y : U64 }, tag : [Has({ x : Str, y : U64 }), Hasnt] } -> { field : { x : Str, y : U64 }, tag : [Has({ x : Str, y : U64 }), Hasnt] },
		stash! : { name : Str, kind : [Plain, Labeled(Str)] }, U64 => {},
		tail : List(U64) -> List(U64),
		tail_words : List(Str) -> List(Str),
		text : Str -> Str,
		tree : Tree -> Tree,
		trimmed : Str -> Str,
		unit_in : {} -> Str,
		words : List(Str) -> List(Str)
	}
	exposes [Answer, Frame, Held, Host, Kept, Labelled, MemoShapes, Padded, Tree]
	packages {}
	provides {
		"roc_answer": answer_for_host,
		# readme: attempt-provided
		"roc_attempt": attempt_for_host,
		# readme: end
		"roc_bytes": bytes_for_host,
		"roc_call_bytes": call_bytes_for_host!,
		"roc_call_greet": call_greet_for_host!,
		"roc_call_matched": call_matched_for_host!,
		"roc_color": color_for_host,
		"roc_dup": dup_for_host,
		"roc_extremes": extremes_for_host,
		"roc_forest": forest_for_host,
		"roc_greet_keep": greet_keep_for_host!,
		"roc_held_all_order": held_all_order_for_host,
		"roc_held_drop": held_drop_for_host,
		"roc_held_many": held_many_for_host,
		"roc_held_maybe": held_maybe_for_host,
		"roc_held_name": held_name_for_host,
		"roc_held_start": held_start_for_host,
		"roc_held_step": held_step_for_host,
		"roc_held_try": held_try_for_host,
		"roc_kept_count": kept_count_for_host,
		"roc_kept_drop": kept_drop_for_host,
		"roc_kept_start": kept_start_for_host,
		"roc_kinded": kinded_for_host,
		"roc_labelled_drop": labelled_drop_for_host,
		"roc_labelled_split": labelled_split_for_host,
		"roc_lookup": lookup_for_host,
		"roc_marked": marked_for_host,
		"roc_memo_fixture": memo_fixture_for_host,
		"roc_memo_fixture_copied": memo_fixture_copied_for_host,
		"roc_memo_fixture_small_built": memo_fixture_small_built_for_host,
		"roc_memo_float": memo_float_for_host,
		"roc_memo_paired": memo_paired_for_host,
		"roc_memo_shown": memo_shown_for_host,
		"roc_memo_taken": memo_taken_for_host,
		"roc_mixed": mixed_for_host,
		"roc_nested": nested_for_host,
		"roc_numbers": numbers_for_host,
		"roc_only": only_for_host,
		"roc_padded": padded_for_host,
		"roc_pair": pair_for_host,
		"roc_scalars": scalars_for_host,
		"roc_shape": shape_for_host,
		"roc_shared": shared_for_host,
		"roc_stash": stash_for_host!,
		"roc_tail": tail_for_host,
		"roc_tail_words": tail_words_for_host,
		"roc_text": text_for_host,
		"roc_tree": tree_for_host,
		"roc_trimmed": trimmed_for_host,
		"roc_unit_in": unit_in_for_host,
		"roc_words": words_for_host,
	}
	hosted {
		"roc_greet": Host.greet!,
		"roc_hosted_keep": Host.keep!,
		"roc_hosted_matched": Host.matched!,
		"roc_hosted_reversed": Host.reversed!,
	}
	targets: {
		arm64mac: {
			inputs: [app],
			output: Archive,
		},
	}

import Answer
import Frame
import Held
import Kept
import Labelled
import Host
import MemoShapes
import Padded
import Tree

bytes_for_host : List(U8) -> List(U8)
bytes_for_host = |b| bytes(b)

scalars_for_host : { b : Bool, i8 : I8, u16 : U16, i32 : I32, u64 : U64, i64 : I64, d : Dec, f : F64 } -> { b : Bool, i8 : I8, u16 : U16, i32 : I32, u64 : U64, i64 : I64, d : Dec, f : F64 }
scalars_for_host = |r| scalars(r)

pair_for_host : (U64, Str) -> (Str, U64)
pair_for_host = |p| pair(p)

padded_for_host : Padded -> Padded
padded_for_host = |p| padded(p)

text_for_host : Str -> Str
text_for_host = |s| text(s)

unit_in_for_host : {} -> Str
unit_in_for_host = |{}| unit_in({})

words_for_host : List(Str) -> List(Str)
words_for_host = |l| words(l)

numbers_for_host : List(U64) -> List(U64)
numbers_for_host = |l| numbers(l)

tail_for_host : List(U64) -> List(U64)
tail_for_host = |l| tail(l)

tail_words_for_host : List(Str) -> List(Str)
tail_words_for_host = |l| tail_words(l)

nested_for_host : { entry : { default : U64, int : Str }, decs : List(Dec), items : List((Str, Dec)), self : Bool } -> { entry : { default : U64, int : Str }, decs : List(Dec), items : List((Str, Dec)), self : Bool }
nested_for_host = |r| nested(r)

trimmed_for_host : Str -> Str
trimmed_for_host = |s| trimmed(s)

marked_for_host : [Empty({}), Full(Str)] -> [Empty({}), Full(Str)]
marked_for_host = |m| marked(m)

extremes_for_host : { d : Dec, ds : List(Dec), i64 : I64, u64 : U64 } -> { d : Dec, ds : List(Dec), i64 : I64, u64 : U64 }
extremes_for_host = |r| extremes(r)

mixed_for_host : [Money(Dec), Words(Str, Str, U64)] -> [Money(Dec), Words(Str, Str, U64)]
mixed_for_host = |m| mixed(m)

shared_for_host : { field : { x : Str, y : U64 }, tag : [Has({ x : Str, y : U64 }), Hasnt] } -> { field : { x : Str, y : U64 }, tag : [Has({ x : Str, y : U64 }), Hasnt] }
shared_for_host = |r| shared(r)

shape_for_host : [Plain, One(Str), Two(U64, Str), Labeled({ a : Str, b : List(Str) })] -> [Plain, One(Str), Two(U64, Str), Labeled({ a : Str, b : List(Str) })]
shape_for_host = |s| shape(s)

color_for_host : [Red, Green, Blue] -> [Red, Green, Blue]
color_for_host = |c| color(c)

tree_for_host : Tree -> Tree
tree_for_host = |t| tree(t)

forest_for_host : List(Tree) -> List(Tree)
forest_for_host = |l| forest(l)

# readme: attempt
attempt_for_host : U64 -> Try(Str, [TooBig(U64), Zero])
attempt_for_host = |n| attempt(n)

# readme: end

answer_for_host : List(U64) -> Answer
answer_for_host = |windows| answer(windows)

only_for_host : [Only(Str, U64)] -> [Only(Str, U64)]
only_for_host = |o| only(o)

call_bytes_for_host! : List(U8) => List(U8)
call_bytes_for_host! = |b| call_bytes!(b)

call_greet_for_host! : Str => Str
call_greet_for_host! = |s| call_greet!(s)

call_matched_for_host! : Str => Str
call_matched_for_host! = |s| call_matched!(s)

kinded_for_host : { name : Str, kind : [Plain, Labeled(Str)] } -> { name : Str, kind : [Plain, Labeled(Str)] }
kinded_for_host = |r| kinded(r)

# readme: lookup
lookup_for_host : U64 -> Try({ a : Str, b : U64 }, [Bad(Str), Missing])
lookup_for_host = |n| lookup(n)

# readme: end

dup_for_host : Tree -> Tree
dup_for_host = |t| dup(t)

greet_keep_for_host! : Str => Str
greet_keep_for_host! = |s| greet_keep!(s)

stash_for_host! : { name : Str, kind : [Plain, Labeled(Str)] }, U64 => {}
stash_for_host! = |r, n| stash!(r, n)

labelled_split_for_host : Str -> { held : Box({ labelled : Labelled(U64) }), plain : Labelled(Str) }
labelled_split_for_host = |label| labelled_split(label)

labelled_drop_for_host : Box({ labelled : Labelled(U64) }) -> {}
labelled_drop_for_host = |held| labelled_drop(held)

held_drop_for_host : Box(Held) -> {}
held_drop_for_host = |held| held_drop(held)

held_many_for_host : Str -> { helds : List({ held : Box(Held), index : U64 }) }
held_many_for_host = |name| held_many(name)

held_all_order_for_host : { helds : List({ held : Box(Held), index : U64 }) } -> Str
held_all_order_for_host = |many| held_all_order(many)

held_start_for_host : Str -> { count : U64, held : Box(Held), log : List(U8) }
held_start_for_host = |name| held_start(name)

held_step_for_host : Box(Held), U8 -> { count : U64, held : Box(Held), log : List(U8) }
held_step_for_host = |held, byte| held_step(held, byte)

held_name_for_host : Box(Held) -> Str
held_name_for_host = |held| held_name(held)

held_maybe_for_host : Str -> [Has({ count : U64, held : Box(Held) }), Hasnt]
held_maybe_for_host = |name| held_maybe(name)

held_try_for_host : Str -> Try({ count : U64, held : Box(Held) }, [Oops, Worse])
held_try_for_host = |name| held_try(name)

kept_start_for_host : U64 -> Box(Kept.Tally)
kept_start_for_host = |count| kept_start(count)

kept_count_for_host : Box(Kept.Tally) -> U64
kept_count_for_host = |kept| kept_count(kept)

kept_drop_for_host : Box(Kept.Tally) -> {}
kept_drop_for_host = |kept| kept_drop(kept)

memo_fixture_for_host : U8 -> MemoShapes
memo_fixture_for_host = |which| memo_fixture(which)

memo_fixture_copied_for_host : U8 -> MemoShapes
memo_fixture_copied_for_host = |which| memo_fixture_copied(which)

memo_fixture_small_built_for_host : U8 -> MemoShapes
memo_fixture_small_built_for_host = |how| memo_fixture_small_built(how)

memo_float_for_host : F64 -> { f : F64 }
memo_float_for_host = |f| memo_float(f)

memo_shown_for_host : Str -> [Hidden, Shown(MemoShapes)]
memo_shown_for_host = |large| memo_shown(large)

memo_paired_for_host : U8 -> [Alone(MemoShapes), Paired(MemoShapes, MemoShapes)]
memo_paired_for_host = |which| memo_paired(which)

memo_taken_for_host : [Gone, Here(MemoShapes)] -> U8
memo_taken_for_host = |taken| memo_taken(taken)
