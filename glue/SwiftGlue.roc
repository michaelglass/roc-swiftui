## Vendored from https://github.com/lukewilliamboswell/roc-native-macos/blob/1b4142f6f5ceea9915662bfb3568bdb12b0230c9/glue/SwiftGlue.roc
## Copyright © 2026 Luke Boswell. Universal Permissive License v1.0 (UPL-1.0): see
## LICENSES/UPL-1.0.txt.
## Extended from upstream for typed values (scalars, strings, records, tuples, tag unions); the
## changes are meant to go back upstream.

## A glue script for Swift hosts. It writes two files:
##
## - `roc_swift_abi.h`, the C declarations Swift needs to call Roc with the
##   C ABI (Swift calls C functions only through a header clang imports): the
##   list, string, `Dec` and box types, the atomic refcount helpers, a `Roc_<Name>` struct for each record
##   and tuple a provided procedure's signature reaches, laid out field by
##   field from the compiler's committed layout and checked with static
##   assertions, a `Roc_<Name>` for each tag union (a struct of the payloads'
##   C union and the discriminant after it, or an integer when no tag has a
##   payload), the runtime symbols the host defines, and the
##   provided symbols. Use it as the host's bridging header.
## - `RocGlue.swift`, which adds what a header leaves to the host:
##   - the shared core, `enum RocCore`: building, reading and releasing
##     `Str` (when a signature reaches it) and `List(T)` with Roc's
##     allocator, following Roc's allocation recipe (a refcount word before
##     the data, the element-count word before it for refcounted elements,
##     the capacity shifted left one bit since the low bit marks a seamless
##     slice, small strings stored inline), the boxes a recursive tag union
##     holds (when a signature reaches one), and changing refcounts only
##     through the header's atomic helpers; the byte-list helpers
##     (`ownedBytes`, `bytes`, `releaseBytes`) sit on top of it, for the
##     value layer's `[UInt8]` and for guarded calls;
##   - for each list of host-handle boxes an argument takes (`List(Box(U64))`),
##     the box's layout (where its refcount sits, and the address Roc frees
##     it at) and a constructor for the list, whose allocation carries the
##     element-count word Roc keeps before the refcount of a list with
##     refcounted elements. Both come from the compiler's layout facts, and
##     the header checks them with static assertions;
##   - the value layer: for each record and tuple, a plain Swift
##     `struct` (`Equatable`, `Hashable`, `Sendable`) with camelCase
##     properties in field-name order (a tuple's `_0` is `f0`),
##     `init(rocValue:)` to copy Roc's value in, `makeRoc()` to make a new
##     Roc value, and `release(_:)` for a Roc value the host owns; `Str` is
##     `String`, `List(T)` an array and `Dec` `Decimal` (exactly, or a
##     `fatalError` naming a `Decimal` that `Dec` cannot hold). A tag union
##     is an `enum` with associated values, its cases in tag-name order (the
##     order Roc numbers them in) and camelCase (`indirect` where a payload
##     holds the union again, which Roc boxes), with the same three
##     conversions. A tag whose one payload is an anonymous record (not a
##     tuple) is a case labelled with the record's fields instead
##     (`Rename({ title : Str, … })` is `case rename(…, title:
##     String)`), and that record has no Swift type unless a signature holds
##     it elsewhere too (its C struct stays); a tag whose one payload is `{}`
##     is a case without one; a `Try` is Swift's `Result`, its error type made to
##     conform to `Error`. One name settles both sides: a named Roc type keeps its name (`Order.Line`
##     nests in Swift, and is `Roc_Order_Line` in C); an anonymous one is
##     named after where it first appears (the one argument of the
##     procedure provided as `roc_pair` is `Pair`, several are `PairArg0`,
##     …, its result is `PairResult`, and one in field `f` of `R` is
##     `R.F`, one in tag `T` of `U` is `U.T`, or `U.T0`, `U.T1`, … when `T`
##     has several payloads, and a `Try`'s are `<Name>Ok` and `<Name>Err`).
##     Two types with one name, or two fields with one Swift or C
##     name, fail the generation naming both; a field C or Swift reserves
##     keeps its Swift name (in backticks) and gets a trailing underscore in
##     C;
##   - the view layer, for hosts that read Roc's data in place instead of
##     copying it: `RocStrView` (`String(view)`, `.utf8` in place),
##     `RocListView<Element>` (a `RandomAccessCollection` reading elements
##     in place), and for each record and tuple a `<Name>.View` class (nested
##     in its value type, so no view takes a name the app or a framework
##     uses) with one computed property per field (heap fields are views,
##     scalars values), for each tag union a `<Name>.View` whose `value` is a
##     `<Name>.Viewed` enum with views as its heap payloads, labelled as the
##     value's cases are (a `Try` is Swift's `Result`, so its view nests in
##     a namespace of the `Try`'s name, `AttemptResult.View`, and its
##     `Viewed` in the view class, as `Result` cannot hold views as its
##     error). Each view holds exactly one Roc reference to the
##     allocation it reads, taken in `init` and dropped in `deinit` (the
##     generated notes before `RocViewElement` say which allocation each
##     kind holds), so any view outlives the one that handed it out. Roc's
##     refcounts are atomic and so are the core's changes to them, so views
##     are `Sendable`. A view whose name a declared type has, or a field a
##     view class declares, fails the generation;
##   - one typed Swift function per provided procedure, named after its
##     provides symbol without `roc_` (`roc_open_order` is
##     `Roc.openOrder`; a symbol without the prefix falls back to the Roc
##     name), whose comment states the ownership the call transfers: it makes a
##     Roc value of each argument with `makeRoc` (which moves into Roc),
##     calls, copies the result out and releases it, so the caller owns
##     nothing (a byte list is `[UInt8]` like any list; boxes and lists of
##     boxes pass as they are and keep today's ownership); a `…View`
##     variant when the result is converted and not a byte list
##     (`Roc.wordsView`), returning the result's view, which owns
##     the result (a record or union returned by value moves into a box the
##     view holds); and a `…Guarded` twin, on Roc's own C
##     values, that calls it under a jump point (`roc_guarded_*` in the
##     header), so a host can unwind a crash or a cancellation out of that
##     call alone (`roc_guard_unwind`) instead of ending the process;
##   - memo inputs: for each declared type whose boxes hold types the glue
##     names, a `RocMemoInput` conformance (a `Try`'s on its namespace) with
##     `rocSameMemory`, `rocAllocations` and `rocRelease` over its C type, so a
##     host holds a Roc value as a noncopyable `RocOwned<T>` (one reference to
##     each allocation it holds, dropped in `deinit`) and compares two by their
##     memory with `T.sameMemory`; all three walk the layout the C structs are
##     written from (`memo_of`), every field but padding, a tag union's tag and
##     then that tag's payloads;
##   - for the hosted functions, the `RocHostedFunctions` protocol, one
##     typed static requirement per hosted function on the value types
##     (`Host.greet! : Str => Str` is `static func hostGreet(_ arg0:
##     String) -> String`), and one `@_cdecl` export per hosted symbol that
##     forwards to the host's conformance, `RocHosted`, so the host
##     implements each one with Swift types and never spells a C signature
##     itself. Roc hands a hosted function every refcounted argument, so
##     the export copies each into a Swift value and releases Roc's; it
##     makes the result with `makeRoc` for Roc to own. A byte list is
##     `[UInt8]` both ways; a returned box of an integer (a host handle)
##     passes as it is. Anonymous types are
##     named after the hosted symbol as for a provided one (`roc_greet`'s
##     are `Greet`, or `GreetArg0`, …, and `GreetResult`).
##
## Supported shapes: `Bool`, the 8- to 64-bit integers, `F64`, `Dec`, `Str`,
## lists, opaque boxes, lists of boxes of an integer (handles), an opaque box as a
## record field (a `RocOpaqueBox` the host holds and passes back once; the record and
## the function returning it get no view; a box of a named record is a Swift type of
## its own instead, `typed_box_name`, as an argument and a result too), records,
## tuples and tag unions (recursive ones and `Try` included) of those, and
## the unit type (an argument of `{}` is not passed, as the C ABI passes
## nothing for it); a hosted function takes the same shapes except lists of
## boxes, takes a box only to give it back in the record it returns, and may also return `{}` or a box of an integer. Every other
## shape (`Dict`, `Set`, a `Try` whose error is not a record, tuple or tag
## union, a one-tag union without a payload, `F32`, 128-bit integers, SIMD
## vectors, functions, opaque types) fails the generation with its name.
## Layout assertions are emitted for 64-bit hosts; a 32-bit host is refused.
app [make_glue] { pf: platform glue }

import pf.Types
import pf.File
import pf.TypeRepr
import pf.GlueInput
import pf.TypeTable
import pf.AbiFieldLayout
import pf.TagUnionRepr
import pf.RecordRepr
import pf.ArgShape
import pf.HostedFunctionInfo

make_glue : List(Types) -> Try(List(File), Str)
make_glue = |types_list| {
	input = GlueInput.from_types(types_list)
	table = TypeTable.from_list(input.types)
	duplicates = named_duplicates(table, signature_roots(table, input))
	var $names = []
	var $signature_types = []
	for entry in input.provides_entries {
		match entry.exported {
			ProvidedProcedure(func) => {
				visible = ArgShape.from_table(table).abi_visible_type_ids(func.args)
				var $index = 0.U64
				for arg in visible {
					$names = named_records(table, duplicates, $names, argument_context(swift_base(entry.name, entry.ffi_symbol), entry.name, visible.len(), $index), arg)?
					$index = $index + 1
				}
				$names = named_records(table, duplicates, $names, { name: "${record_name(swift_base(entry.name, entry.ffi_symbol))}Result", place: "${entry.name} returns" }, func.ret)?
				$signature_types = $signature_types.concat(visible).append(func.ret)
			}
			ProvidedData(_) => return Err("SwiftGlue: provided data (${entry.name}) is not supported")
		}
	}
	for func in input.hosted_functions {
		base = swift_base(func.name, func.ffi_symbol)
		visible = ArgShape.from_table(table).abi_visible_type_ids(func.arg_type_ids)
		var $index = 0.U64
		for arg in visible {
			$names = named_records(table, duplicates, $names, argument_context(base, func.name, visible.len(), $index), arg)?
			$index = $index + 1
		}
		$names = named_records(table, duplicates, $names, { name: "${record_name(base)}Result", place: "${func.name} returns" }, func.ret_type_id)?
		$signature_types = $signature_types.concat(visible).append(func.ret_type_id)
	}
	# An anonymous record no signature holds but as a tag's one payload has no Swift type:
	# the tag's case is labelled with its fields.
	in_structs = struct_shapes(table, $signature_types)
	names = $names.map(
		|named|
			match (named.kind, table.get(named.type_id)) {
				(Record, RocRecord(record)) =>
					if (is_fields_record(record) and !in_structs.contains(named.shape)) { ..named, kind: Fields } else named
				_ => named
			},
	)
	var $hosted_protocol = ""
	var $hosted_exports = ""
	var $hosted_decls = ""
	for func in input.hosted_functions {
		h = hosted_glue(table, names, func)?
		$hosted_protocol = Str.concat($hosted_protocol, h.requirement)
		$hosted_exports = Str.concat($hosted_exports, h.export)
		$hosted_decls = Str.concat($hosted_decls, h.decl)
	}
	var $wrappers = ""
	var $guards = ""
	var $externs = ""
	var $handles = []
	var $wrapper_names = []
	var $owned_shapes = []
	var $viewed = Bool.False
	for entry in input.provides_entries {
		match entry.exported {
			ProvidedProcedure(func) => {
				wrapper = camel(swift_base(entry.name, entry.ffi_symbol))
				match $wrapper_names.find_first(|known| known.wrapper == wrapper) {
					Ok(known) => return Err("SwiftGlue: `${known.name}` and `${entry.name}` are both `Roc.${wrapper}` in Swift")
					Err(_) => {}
				}
				$wrapper_names = $wrapper_names.append({ name: entry.name, wrapper })
				# Its `…View` variant, when it has one, is claimed too.
				if has_view(table, names, func.ret) {
					view_wrapper = "${wrapper}View"
					match $wrapper_names.find_first(|known| known.wrapper == view_wrapper) {
						Ok(known) => return Err("SwiftGlue: `${known.name}` and `${entry.name}` are both `Roc.${view_wrapper}` in Swift")
						Err(_) => {}
					}
					$wrapper_names = $wrapper_names.append({ name: entry.name, wrapper: view_wrapper })
				}
				# So is its `…Owned` variant, when its result is a memo input.
				if owned_input(table, names, func.ret).is_ok() {
					$owned_shapes = $owned_shapes.append(table.shape_id(func.ret))
					owned_wrapper = "${wrapper}Owned"
					match $wrapper_names.find_first(|known| known.wrapper == owned_wrapper) {
						Ok(known) => return Err("SwiftGlue: `${known.name}` and `${entry.name}` are both `Roc.${owned_wrapper}` in Swift")
						Err(_) => {}
					}
					$wrapper_names = $wrapper_names.append({ name: entry.name, wrapper: owned_wrapper })
				}
				# Only the arguments the C ABI passes are parameters: a zero-sized
				# one (`{}`) is not passed, as for a hosted function.
				visible = ArgShape.from_table(table).abi_visible_type_ids(func.args)
				for arg in visible {
					match handle_list(table, entry.name, arg)? {
						Ok(found) =>
							if !$handles.any(|known| known.inner_name == found.inner_name) {
								$handles = $handles.append(found)
							}
						Err(NotHandles) => {}
					}
				}
				p = procedure(table, names, entry.name, entry.ffi_symbol, visible, func.ret).map_err(|e| in_entry(entry.name, e))?
				$wrappers = Str.concat($wrappers, p.swift)
				$viewed = $viewed or p.viewed
				$guards = Str.concat($guards, guarded_decl(table, names, entry.ffi_symbol, visible, func.ret).map_err(|e| in_entry(entry.name, e))?)
				$externs = Str.concat($externs, extern_decl(table, names, entry.ffi_symbol, visible, func.ret).map_err(|e| in_entry(entry.name, e))?)
			}
			ProvidedData(_) => {}
		}
	}
	view_collision(names)?
	boxes = typed_boxes(table, names, signature_roots(table, input))?
	droppers = typed_box_droppers(table, input, boxes)?
	var $records = ""
	var $values = ""
	var $views = ""
	var $memos = ""
	var $errors = []
	for named in names {
		match named.kind {
			Record => {
				$records = Str.concat($records, record_struct(table, names, named)?)
				$values = Str.concat($values, value_struct(table, names, named)?)
				if !reaches_opaque_box(table, named.type_id) {
					$views = Str.concat($views, record_view(table, names, named)?)
				}
			}
			Union => {
				$records = Str.concat($records, union_struct(table, names, named)?)
				$values = Str.concat($values, union_value(table, names, named)?)
				if !reaches_opaque_box(table, named.type_id) {
					$views = Str.concat($views, union_view(table, names, named)?)
				}
			}
			Try(payloads) => {
				$records = Str.concat($records, union_struct(table, names, named)?)
				$values = Str.concat($values, union_value(table, names, named)?)
				if !reaches_opaque_box(table, named.type_id) {
					$views = Str.concat($views, union_view(table, names, named)?)
				}
				error = error_type(table, names, named, payloads.err)?
				if !$errors.contains(error) {
					$errors = $errors.append(error)
				}
			}
			Fields => {
				$records = Str.concat($records, record_struct(table, names, named)?)
			}
		}
	}
	# After the value layer, so a type it refuses fails there, with its message.
	for named in names {
		match named.kind {
			Fields => {}
			_ =>
				if holdable(table, names, named.type_id) {
					$memos = Str.concat($memos, memo_conformance(table, names, named)?)
					match named.kind {
						Union if $owned_shapes.contains(named.shape) => {
							$memos = Str.concat($memos, memo_cases(table, names, named)?)
						}
						_ => {}
					}
				}
		}
	}
	$values = Str.join_with([Str.join_with(namespaces(names, boxes).map(namespace_decl), ""), Str.join_with(droppers.map(|d| typed_box_decl(d.box, d.symbol)), ""), $values, Str.join_with($errors.map(|e| "\n/// The error of a Roc `Try`.\nextension ${e}: Error {}\n"), "")], "")
	signature_types = $signature_types
	uses = |wanted| signature_types.any(|type_id| reaches(table, type_id, wanted))
	str_decl = if (uses(is_str)) roc_str_decl else ""
	dec_decl = if (uses(is_dec)) roc_dec_decl else ""
	hosted_header = if ($hosted_decls.is_empty()) "" else Str.concat("\n// Hosted symbols: the host defines them (RocGlue.swift exports each one\n// and forwards it to the host's `RocHosted`); compiled Roc calls them.\n", $hosted_decls)
	header = Str.join_with([origin_header, header_prelude, str_decl, dec_decl, Str.join_with($handles.map(handle_asserts), ""), $records, runtime_decls, $externs, hosted_header, guard_prelude, $guards, "#endif\n"], "")
	hosted_section = if ($hosted_protocol.is_empty()) "" else Str.join_with([hosted_prelude, $hosted_protocol, "}\n\n/// The host's implementation must meet every requirement.\nprivate let rocHostedConformance: RocHostedFunctions.Type = RocHosted.self\n\n", $hosted_exports], "")
	foundation = if (uses(is_dec)) "import Foundation\n\n" else ""
	# Views are declared for every declared type and every converted result.
	views = $viewed or !names.is_empty()
	core = Str.join_with([origin_header, swift_prelude, foundation, core_prelude, if (uses(is_moving_list(table))) moving_core else "", if (droppers.is_empty()) "" else unhanded_core, if (uses(is_str)) str_core else "", if (uses(is_dec)) dec_core else "", if (views or uses(boxes_union(table)) or uses(is_opaque_box(table))) box_core else "", if (uses(is_untyped_box(table))) opaque_box_core else ""], "")
	values_section = if ($values.is_empty()) "" else Str.concat(values_prelude, $values)
	views_section = if (views) Str.join_with([view_core, if (uses(is_str)) str_view_core else "", if (uses(is_dec)) dec_view_core else "", $views], "") else ""
	memos_section = if (names.is_empty()) "" else Str.join_with([memo_core, if (uses(is_str)) memo_str_core else "", $memos], "")
	swift = Str.join_with([core, Str.join_with($handles.map(handle_helpers), ""), values_section, views_section, memos_section, "\n/// The platform's provided procedures.\nenum Roc {\n", $wrappers, "}\n", hosted_section], "")
	Ok([{ name: "roc_swift_abi.h", content: header }, { name: "RocGlue.swift", content: swift }])
}

is_str : TypeRepr -> Bool
is_str = |repr|
	match repr {
		RocStr => Bool.True
		_ => Bool.False
	}

is_dec : TypeRepr -> Bool
is_dec = |repr|
	match repr {
		RocDec => Bool.True
		_ => Bool.False
	}

## A generation error raised while emitting the entry point `name`.
in_entry : Str, Str -> Str
in_entry = |name, error| "${error} (in ${name})"

## The lines every generated file starts with: where it comes from, and the licence of the
## templates it copies, in `//` comments, which both C and Swift read.
origin_header : Str
origin_header =
	\\// Generated by glue/SwiftGlue.roc. Do not edit.
	\\// Derived from Luke Boswell's roc-native-macos: Copyright © 2026 Luke Boswell,
	\\// Universal Permissive License v1.0 (see LICENSES/UPL-1.0.txt).
	\\

header_prelude : Str
header_prelude =
	\\// The C ABI declarations for a Swift host; use as its bridging header.
	\\#ifndef ROC_SWIFT_ABI_H
	\\#define ROC_SWIFT_ABI_H
	\\
	\\#include <stddef.h>
	\\#include <stdint.h>
	\\#include <stdbool.h>
	\\#include <setjmp.h>
	\\
	\\#if UINTPTR_MAX != UINT64_MAX
	\\#error "SwiftGlue emits layouts for 64-bit hosts only"
	\\#endif
	\\
	\\/// A Roc list: elements, length, then capacity shifted left one bit (low
	\\/// bit set: a seamless slice, and the rest is its allocation pointer).
	\\typedef struct {
	\\    void *_Nullable elements;
	\\    size_t length;
	\\    size_t capacity_or_alloc_ptr;
	\\} RocList;
	\\_Static_assert(sizeof(RocList) == 24, "RocList size");
	\\_Static_assert(offsetof(RocList, length) == 8, "RocList.length offset");
	\\_Static_assert(offsetof(RocList, capacity_or_alloc_ptr) == 16, "RocList.capacity_or_alloc_ptr offset");
	\\
	\\/// A box over a value only Roc can release: pass it back to Roc.
	\\typedef void *_Nullable RocBox;
	\\
	\\/// Refcounts are atomic, as Roc's own changes to them are: a retain is a
	\\/// relaxed increment and a release an acquire-release decrement. The
	\\/// refcount word sits just before an allocation's data and starts at 1
	\\/// (unique); 0 marks static data, which is never changed.
	\\static inline void roc_refcount_retain(intptr_t *_Nonnull refcount) {
	\\    if (__atomic_load_n(refcount, __ATOMIC_RELAXED) == 0) return;
	\\    __atomic_fetch_add(refcount, 1, __ATOMIC_RELAXED);
	\\}
	\\
	\\/// Drops one reference; true when it was the last (the old value was 1), so
	\\/// the caller releases what the allocation holds and frees it.
	\\static inline bool roc_refcount_release(intptr_t *_Nonnull refcount) {
	\\    if (__atomic_load_n(refcount, __ATOMIC_RELAXED) == 0) return false;
	\\    return __atomic_fetch_sub(refcount, 1, __ATOMIC_ACQ_REL) == 1;
	\\}
	\\
	\\

runtime_decls : Str
runtime_decls =
	\\// Runtime symbols the host defines; compiled Roc calls them directly.
	\\// roc_alloc and roc_realloc never return NULL.
	\\void *_Nonnull roc_alloc(size_t length, size_t alignment);
	\\void roc_dealloc(void *_Nullable ptr, size_t alignment);
	\\void *_Nonnull roc_realloc(void *_Nullable ptr, size_t new_length, size_t alignment);
	\\void roc_dbg(const uint8_t *_Nullable bytes, size_t len);
	\\void roc_expect_failed(const uint8_t *_Nullable bytes, size_t len);
	\\void roc_crashed(const uint8_t *_Nullable bytes, size_t len);
	\\
	\\// Provided symbols.
	\\

## A record, tuple or tag union the glue declares, one per shape: `name` is
## its Swift type (dotted when nested, as `Order.Line`), and the same name
## with dots as underscores is its C type (`c_name`), so the two cannot
## drift. `origin` says where the type comes from, for error messages, and
## `kind` what the glue declares for it: a `Try` is Swift's `Result`, so
## `name` names only its C struct.
Named : { shape : U64, name : Str, type_id : U64, origin : Str, kind : Kind }

## A record or tuple (a struct on both sides), a tag union (a C struct or
## integer and a Swift enum), a `Try` with its two payloads, or an anonymous
## record that is only ever a tag's one payload (`Fields`: a C struct, and on
## the Swift side the labels of the tag's case, so no Swift type).
Kind : [Record, Union, Try(TryPayloads), Fields]

## The payload types of a `Try`'s `Ok` and `Err`.
TryPayloads : { ok : U64, err : U64 }

## The payloads of `union` when it is Roc's `Try` (named `Try`, tags `Err`
## and `Ok` with one payload each; it has no `TypeRepr` of its own).
try_payloads : TagUnionRepr -> Try(TryPayloads, [NotTry])
try_payloads = |union|
	if union.name != "Try" {
		Err(NotTry)
	} else {
		match union.tags {
			[err, ok] if err.name == "Err" and ok.name == "Ok" =>
				match (err.payload, ok.payload) {
					([e], [o]) => Ok({ ok: o, err: e })
					_ => Err(NotTry)
				}
			_ => Err(NotTry)
		}
	}

## Whether the compiler named `union` itself, after its tags in name order
## joined by `Or` (`OneOrPlain`): an anonymous union. A nominal union keeps
## its own name.
is_anonymous_union : TagUnionRepr -> Bool
is_anonymous_union = |union| union.name == Str.join_with(union.tags.map(|t| t.name), "Or")

## `Dict` and `Set` reach the glue as one-tag unions (`HashMap`) over a
## record of the hash map's internals; the glue refuses them by name.
is_dict_or_set : TagUnionRepr -> Bool
is_dict_or_set = |union| union.name == "Dict" or union.name == "Set"

## Whether a record, as a tag's one payload, becomes the labels of the tag's
## Swift case: an anonymous record that is not a tuple. (A named record keeps
## its struct, as does a tuple, whose fields would be `f0`, `f1`.)
is_fields_record : RecordRepr -> Bool
is_fields_record = |record| record.anonymous and !record.fields.all(|f| f.is_padding or is_tuple_field(f.name))

## The record a tag's payloads are when they become the labels of its Swift
## case: one anonymous record (not a tuple, not zero-sized) as the one payload
## of a tag of a union that is not a `Try` (whose `Ok` and `Err` are `Result`'s
## types).
fields_payload : TypeTable, TagUnionRepr, List(U64) -> Try(U64, [Positional])
fields_payload = |table, union, payloads|
	match (try_payloads(union), payloads) {
		(Err(NotTry), [payload]) =>
			match table.get(payload) {
				RocRecord(record) => if (is_fields_record(record) and !table.is_zero_sized(payload)) Ok(payload) else Err(Positional)
				_ => Err(Positional)
			}
		_ => Err(Positional)
	}

## The shapes of the records the signature types `roots` hold anywhere but
## as the labels of a tag's case (`fields_payload`): as a signature type, a
## record field, a list element, a box's contents, a `Try`'s payload or one
## of several payloads. Those records keep their Swift struct.
struct_shapes : TypeTable, List(U64) -> List(U64)
struct_shapes = |table, roots| {
	var $seen = []
	var $shapes = []
	var $pending = roots.map(|r| { type_id: r, as_fields: Bool.False })
	while !$pending.is_empty() {
		next = match $pending.last() {
			Ok(n) => n
			Err(_) => {
				crash "glue invariant violated: a pending list that is not empty has no last"
			}
		}
		$pending = $pending.drop_last(1)
		if !$seen.contains(next) {
			$seen = $seen.append(next)
			match table.get(next.type_id) {
				RocRecord(_) => {
					if !next.as_fields {
						$shapes = $shapes.append(table.shape_id(next.type_id))
					}
					for field in table.layout(next.type_id).record_fields() {
						if !field.is_padding {
							$pending = $pending.append({ type_id: field.type_id, as_fields: Bool.False })
						}
					}
				}
				RocTagUnion(union) =>
					if !is_dict_or_set(union) {
						for tag in table.layout(next.type_id).tag_layouts() {
							as_fields = fields_payload(table, union, tag.payload).is_ok()
							for payload in tag.payload {
								$pending = $pending.append({ type_id: payload, as_fields })
							}
						}
					}
				RocList(element) => {
					$pending = $pending.append({ type_id: element, as_fields: Bool.False })
				}
				RocBox(inner) => {
					$pending = $pending.append({ type_id: inner, as_fields: Bool.False })
				}
				_ => {}
			}
		}
	}
	$shapes
}

## The C struct of a named record or tuple: `Order.Line` is
## `Roc_Order_Line`. A Swift name's segments hold no underscores, so no
## two Swift names share a C name.
c_name : Named -> Str
c_name = |named| "Roc_${named.name.replace_each(".", "_")}"

## Where an anonymous record or tuple appears: the Swift name it gets there,
## and the place an error message names (`pair_for_host returns`).
Context : { name : Str, place : Str }

## The base a provided procedure's Swift names are built from: its provides
## symbol without the `roc_` prefix (`"roc_pair": pair_for_host` is `pair`),
## or its Roc name when the symbol has no such prefix.
swift_base : Str, Str -> Str
swift_base = |name, symbol| if (symbol.starts_with("roc_")) Str.drop_prefix(symbol, "roc_") else name

## The context of argument `index` of `count` of the provided procedure
## `entry`, whose Swift base is `base`: the one argument of `pair` is named
## `Pair`; several are `PairArg0`, `PairArg1`, ….
argument_context : Str, Str, U64, U64 -> Context
argument_context = |base, entry, count, index|
	if count == 1 {
		{ name: record_name(base), place: "${entry} takes" }
	} else {
		{ name: "${record_name(base)}Arg${index.to_str()}", place: "${entry} takes as argument ${index.to_str()}" }
	}

## Every type a signature holds: each provided procedure's and hosted function's arguments (those
## the C ABI passes) and result.
signature_roots : TypeTable, GlueInput -> List(U64)
signature_roots = |table, input| {
	shapes = ArgShape.from_table(table)
	provided = input.provides_entries.join_map(
		|entry|
			match entry.exported {
				ProvidedProcedure(func) => shapes.abi_visible_type_ids(func.args).append(func.ret)
				ProvidedData(_) => []
			},
	)
	provided.concat(input.hosted_functions.join_map(|func| shapes.abi_visible_type_ids(func.arg_type_ids).append(func.ret_type_id)))
}

## The Roc names more than one shape has among the types `roots` reach without passing a box:
## the only types the glue names. What is behind a box is never named (the host holds the box
## opaque), so it cannot collide: a generic type a box holds at many instantiations (a page's
## tree, one per message type) keeps its plain name for the one instantiation named.
named_duplicates : TypeTable, List(U64) -> List(Str)
named_duplicates = |table, roots| {
	found = roots.fold([], |so_far, root| names_reached(table, so_far, [], root))
	found
		.keep_if(|one| found.any(|other| other.name == one.name and other.shape != one.shape))
		.map(|one| one.name)
		.fold([], |so_far, name| if (so_far.contains(name)) so_far else so_far.append(name))
}

## `found` with each named record and tag union `type_id` reaches without passing a box, through
## types not in `visiting` (a tree's children add nothing new).
names_reached : TypeTable, List({ name : Str, shape : U64 }), List(U64), U64 -> List({ name : Str, shape : U64 })
names_reached = |table, found, visiting, type_id|
	if visiting.contains(type_id) {
		found
	} else {
		inner = visiting.append(type_id)
		shape = table.shape_id(type_id)
		noted = |name| if (found.any(|f| f.name == name and f.shape == shape)) found else found.append({ name, shape })
		match table.get(type_id) {
			RocRecord(record) => {
				own = if (record.anonymous) found else noted(record.name)
				table.layout(type_id).record_fields().fold(own, |so_far, field| if (field.is_padding) so_far else names_reached(table, so_far, inner, field.type_id))
			}
			RocTagUnion(union) => {
				own = if (is_anonymous_union(union)) found else noted(union.name)
				table.layout(type_id).tag_layouts().fold(own, |so_far, tag| tag.payload.fold(so_far, |acc, payload| names_reached(table, acc, inner, payload)))
			}
			RocList(element) => names_reached(table, found, inner, element)
			_ => found
		}
	}

## `known` with every record and tuple `type_id` reaches appended, each
## after the records its fields hold, so C sees a struct before its use. A
## named record keeps its Roc name (a shape suffix tells apart two shapes
## that share a name); an anonymous one, a tuple included, takes the name
## its context gives, and one in a field `f` of `R` is `R.F` (a tuple's `_0`
## is `F0`). A shape already known keeps its first name. Two shapes with one
## name, or a name Swift cannot declare, fail the generation naming both.
## Boxes are opaque to the header, so nothing behind one is reached.
named_records : TypeTable, List(Str), List(Named), Context, U64 -> Try(List(Named), Str)
named_records = |table, duplicates, known, context, type_id| named_records_in(table, duplicates, known, [], context, type_id)

## `named_records`, `visiting` the shapes whose fields or payloads are being
## named: a type that holds itself through a list (a tree's children) is named
## once, when its own naming finishes. Before this, such a type sent the naming round
## forever.
named_records_in : TypeTable, List(Str), List(Named), List(U64), Context, U64 -> Try(List(Named), Str)
named_records_in = |table, duplicates, known, visiting, context, type_id|
	match table.get(type_id) {
		RocRecord(record) => {
			shape = table.shape_id(type_id)
			if table.is_zero_sized(type_id) or known.any(|k| k.shape == shape) or visiting.contains(shape) {
				Ok(known)
			} else {
				kind = if (record.fields.all(|f| f.is_padding or is_tuple_field(f.name))) "tuple" else "anonymous record"
				(name, origin) = if record.anonymous {
					(context.name, "the ${kind} ${context.place}")
				} else {
					(Str.concat(swift_type_name(record.name), table.shape_suffix(duplicates, record.name, type_id)), "the Roc type `${record.name}`")
				}
				_ = checked_name(known, name, origin)?
				var $known = known
				for field in table.layout(type_id).record_fields() {
					if !field.is_padding {
						$known = named_records_in(table, duplicates, $known, visiting.append(shape), { name: "${name}.${field_type_segment(field.name)}", place: "in field `${field.name}` of `${name}`" }, field.type_id)?
					}
				}
				match $known.find_first(|k| k.name == name) {
					Ok(other) => Err(name_collision(name, other.origin, origin))
					Err(_) => Ok($known.append({ shape, name, type_id, origin, kind: Record }))
				}
			}
		}
		RocTagUnion(union) => {
			shape = table.shape_id(type_id)
			if is_dict_or_set(union) or table.is_zero_sized(type_id) or known.any(|k| k.shape == shape) or visiting.contains(shape) {
				Ok(known)
			} else {
				(name, origin, kind) = match try_payloads(union) {
					Ok(payloads) => (context.name, "the Try ${context.place}", Try(payloads))
					Err(NotTry) =>
						if is_anonymous_union(union) {
							(context.name, "the anonymous tag union ${context.place}", Union)
						} else {
							(Str.concat(swift_type_name(union.name), table.shape_suffix(duplicates, union.name, type_id)), "the Roc type `${union.name}`", Union)
						}
				}
				checked = checked_name(known, name, origin)?
				var $known = known
				match kind {
					Try(payloads) => {
						$known = named_records_in(table, duplicates, $known, visiting.append(shape), { name: "${checked}Ok", place: "in `Ok` of `${checked}`" }, payloads.ok)?
						$known = named_records_in(table, duplicates, $known, visiting.append(shape), { name: "${checked}Err", place: "in `Err` of `${checked}`" }, payloads.err)?
					}
					_ =>
						for tag in table.layout(type_id).tag_layouts() {
							var $index = 0.U64
							for payload in tag.payload {
								segment = if (tag.payload.len() == 1) tag.name else "${tag.name}${$index.to_str()}"
								$known = named_records_in(table, duplicates, $known, visiting.append(shape), { name: "${checked}.${segment}", place: "in tag `${tag.name}` of `${checked}`" }, payload)?
								$index = $index + 1
							}
						}
				}
				match $known.find_first(|k| k.name == checked) {
					Ok(other) => Err(name_collision(checked, other.origin, origin))
					Err(_) => Ok($known.append({ shape, name: checked, type_id, origin, kind }))
				}
			}
		}
		RocList(element) => named_records_in(table, duplicates, known, visiting, context, element)
		_ => Ok(known)
	}

## `name`, once it is a name Swift can declare and no known type has it, or
## the generation error naming both.
checked_name : List(Named), Str, Str -> Try(Str, Str)
checked_name = |known, name, origin| {
	for segment in name.split_on(".") {
		if !is_type_segment(segment) and !(segment == "RocView" and !origin.starts_with("the Roc type `RocView")) {
			return Err("SwiftGlue: ${origin} would be named `${name}` in Swift, which it cannot declare (each part must be an ASCII UpperCamel name, and not ${Str.join_with(reserved_type_names, ", ")} or a name starting with Roc)")
		}
	}
	match known.find_first(|k| k.name == name) {
		Ok(other) => Err(name_collision(name, other.origin, origin))
		Err(_) => Ok(name)
	}
}

## The error for two types named `name`, their origins in byte order so the
## message does not depend on the order the glue meets them.
name_collision : Str, Str, Str -> Str
name_collision = |name, a, b| {
	(first, second) = if (by_text(a, b) == After) (b, a) else (a, b)
	"SwiftGlue: two types are both named `${name}`: ${first} and ${second}"
}

## Whether `segment` can name a Swift type the glue declares: ASCII letters
## and digits, a capital first, not a name Swift or the generated code uses,
## and not in the glue's own `Roc…` namespace.
is_type_segment : Str -> Bool
is_type_segment = |segment| {
	bytes = segment.to_utf8()
	starts_upper =
		match bytes.first() {
			Ok(first) => first >= 'A' and first <= 'Z'
			Err(_) => Bool.False
		}
	starts_upper and bytes.all(|b| (b >= 'A' and b <= 'Z') or (b >= 'a' and b <= 'z') or (b >= '0' and b <= '9')) and !reserved_type_names.contains(segment) and !segment.starts_with("Roc")
}

## Swift's reserved type names and the standard types the generated code
## spells: a Roc type of one of these names would shadow it.
reserved_type_names : List(Str)
reserved_type_names = ["Any", "Array", "Bool", "Decimal", "Double", "Equatable", "Error", "Hashable", "Int", "Int128", "Int16", "Int32", "Int64", "Int8", "MemoryLayout", "Never", "Optional", "Protocol", "Result", "Self", "Sendable", "String", "Type", "UInt128", "UInt16", "UInt32", "UInt64", "UInt8", "UnsafeMutablePointer", "UnsafeMutableRawPointer", "UnsafeRawPointer", "Void"]

## A Roc type's name in Swift: its own, but `View` (and what is nested in it) is `RocView`. A Swift
## type of the host's own module named `View` would hide SwiftUI's, and every `struct S: View` with
## it. No Roc type has the name already: one starting with `Roc` is refused.
swift_type_name : Str -> Str
swift_type_name = |name| if (name == "View" or name.starts_with("View.")) "Roc${name}" else name

## Whether a record field is a tuple's positional field: `_0`, `_1`, ….
is_tuple_field : Str -> Bool
is_tuple_field = |name|
	match name.to_utf8() {
		['_', .. as digits] => !digits.is_empty() and digits.all(|b| b >= '0' and b <= '9')
		_ => Bool.False
	}

## A field as a Swift type name segment: `warm_up` is `WarmUp`, `_0` is `F0`.
field_type_segment : Str -> Str
field_type_segment = |name|
	if is_tuple_field(name) {
		Str.concat("F", Str.drop_prefix(name, "_"))
	} else {
		Str.join_with(name.split_on("_").map(capitalized), "")
	}

## A field as a Swift property, unescaped: `warm_up` is `warmUp`, `_0` is `f0`.
field_property : Str -> Str
field_property = |name|
	if is_tuple_field(name) {
		Str.concat("f", Str.drop_prefix(name, "_"))
	} else {
		match name.split_on("_").drop_if(|part| part.is_empty()) {
			[first, .. as rest] => Str.concat(first, Str.join_with(rest.map(capitalized), ""))
			[] => name
		}
	}

## A Swift identifier in backticks when Swift reserves it.
escaped : Str -> Str
escaped = |name| if (swift_keywords.contains(name)) "`${name}`" else name

## A property name as an argument label: only these keywords need backticks
## there.
label : Str -> Str
label = |name| if (["inout", "var", "let"].contains(name)) "`${name}`" else name

## A field's C struct member: its Roc name, with a trailing underscore when
## C, Objective-C (Swift parses the header as Objective-C), the header's
## macros or Swift reserve it, so Swift reads every member unescaped.
c_member : Str -> Str
c_member = |name| if (c_reserved.contains(name) or swift_keywords.contains(name)) "${name}_" else name

## C23's keywords, Objective-C's, and the lowercase macros the header's
## includes define.
c_reserved : List(Str)
c_reserved = ["alignas", "alignof", "auto", "bool", "break", "bycopy", "byref", "case", "char", "const", "constexpr", "continue", "default", "do", "double", "else", "enum", "extern", "false", "float", "for", "goto", "id", "if", "in", "inline", "inout", "int", "jmp_buf", "long", "nullptr", "offsetof", "oneway", "out", "register", "restrict", "return", "self", "setjmp", "short", "signed", "sizeof", "static", "static_assert", "struct", "super", "switch", "thread_local", "true", "typedef", "typeof", "typeof_unqual", "union", "unsigned", "void", "volatile", "while", "_cmd"]

swift_keywords : List(Str)
swift_keywords = ["Any", "Protocol", "Self", "Type", "as", "associatedtype", "break", "case", "catch", "class", "continue", "default", "defer", "deinit", "do", "else", "enum", "extension", "fallthrough", "false", "fileprivate", "for", "func", "guard", "if", "import", "in", "init", "inout", "internal", "is", "let", "nil", "open", "operator", "private", "precedencegroup", "protocol", "public", "repeat", "rethrows", "return", "self", "static", "struct", "subscript", "super", "switch", "throw", "throws", "true", "try", "typealias", "var", "where", "while"]

## The name `named_records` gave the record, tuple or tag union `type_id`.
named_of : TypeTable, List(Named), U64 -> Named
named_of = |table, names, type_id| {
	shape = table.shape_id(type_id)
	match names.find_first(|n| n.shape == shape) {
		Ok(named) => named
		Err(_) => {
			crash "glue invariant violated: type ${type_id.to_str()} was not named"
		}
	}
}

## Whether `type_id`, or a record field, list element or tag payload it
## holds, is `wanted`.
reaches : TypeTable, U64, (TypeRepr -> Bool) -> Bool
reaches = |table, type_id, wanted| reaches_in(table, [], type_id, wanted)

## `reaches`, through types not in `visiting`: a type met again inside
## itself (a tree's children) adds nothing new. Before this, such a type was walked
## forever.
reaches_in : TypeTable, List(U64), U64, (TypeRepr -> Bool) -> Bool
reaches_in = |table, visiting, type_id, wanted| {
	repr = table.get(type_id)
	if wanted(repr) {
		Bool.True
	} else if visiting.contains(type_id) {
		Bool.False
	} else {
		inner = visiting.append(type_id)
		match repr {
			RocRecord(_) => table.layout(type_id).record_fields().any(|field| !field.is_padding and reaches_in(table, inner, field.type_id, wanted))
			RocList(element) => reaches_in(table, inner, element, wanted)
			RocTagUnion(_) => table.layout(type_id).tag_layouts().any(|tag| tag.payload.any(|payload| reaches_in(table, inner, payload, wanted)))
			# A union in its own payload, or in a type it holds.
			RocBox(union) if boxes_union(table)(repr) => reaches_in(table, inner, union, wanted)
			_ => Bool.False
		}
	}
}

## Whether a type is a box of a tag union: a recursive union's occurrence
## in its own payload. (The only box `reaches` looks inside.)
boxes_union : TypeTable -> (TypeRepr -> Bool)
boxes_union = |table| |repr|
	match repr {
		RocBox(inner) =>
			match table.get(inner) {
				RocTagUnion(_) => Bool.True
				_ => Bool.False
			}
		_ => Bool.False
	}

## Whether a type is a box that is not a recursive union's own occurrence: one
## Roc hands to the host to hold, without looking inside.
is_opaque_box : TypeTable -> (TypeRepr -> Bool)
is_opaque_box = |table| |repr|
	match repr {
		RocBox(_) => !boxes_union(table)(repr)
		_ => Bool.False
	}

## Whether `type_id` holds an opaque box (never behind another such box).
reaches_opaque_box : TypeTable, U64 -> Bool
reaches_opaque_box = |table, type_id| reaches(table, type_id, is_opaque_box(table))

## The Swift type of the opaque box `repr` when the record it holds is named: `Box(Held)`,
## with `Held := { … }`, is `Held` in Swift, a type of its own, so a box of one named record
## cannot be passed where a box of another is taken. A box of an anonymous record is
## `Untyped`: the shared `RocOpaqueBox`.
typed_box_name : TypeTable, TypeRepr -> Try(Str, [Untyped])
typed_box_name = |table, repr|
	match repr {
		RocBox(inner) if is_opaque_box(table)(repr) =>
			match table.get(inner) {
				RocRecord(record) if !record.anonymous => Ok(record.name)
				_ => Err(Untyped)
			}
		_ => Err(Untyped)
	}

## The Swift type the host holds the opaque box `repr` as: its own (`typed_box_name`), or the
## shared `RocOpaqueBox`.
opaque_box_swift : TypeTable, TypeRepr -> Str
opaque_box_swift = |table, repr|
	match typed_box_name(table, repr) {
		Ok(name) => name
		Err(Untyped) => "RocOpaqueBox"
	}

## Whether a type is an opaque box of an anonymous record, held as the shared `RocOpaqueBox`.
is_untyped_box : TypeTable -> (TypeRepr -> Bool)
is_untyped_box = |table| |repr| is_opaque_box(table)(repr) and typed_box_name(table, repr).is_err()

## Whether a type is a typed opaque box (`typed_box_name`): noncopyable in Swift.
is_typed_box : TypeTable -> (TypeRepr -> Bool)
is_typed_box = |table| |repr| is_opaque_box(table)(repr) and typed_box_name(table, repr).is_ok()

## Whether `type_id`'s Swift type is noncopyable (`~Copyable`): it is a typed box, or a record,
## list or tag union holding one (never behind another box). A noncopyable value moves: a
## wrapper that takes one consumes it, so a typed box cannot be passed back to Roc twice.
noncopyable : TypeTable, U64 -> Bool
noncopyable = |table, type_id| reaches(table, type_id, is_typed_box(table))

## Whether a type is a list whose elements are noncopyable: a `RocMoving` in Swift.
is_moving_list : TypeTable -> (TypeRepr -> Bool)
is_moving_list = |table| |repr|
	match repr {
		RocList(element) => noncopyable(table, element)
		_ => Bool.False
	}

## An opaque box the glue declares a Swift type for (`typed_box_name`): its Swift name, the
## shape of the record it holds, and where it comes from, for error messages.
TypedBox : { name : Str, shape : U64, origin : Str }

## The typed opaque boxes the types `roots` reach without passing a box, each once, in the
## order met. A name Swift cannot declare, or one a declared type has, fails the generation,
## as does a name two different records boxed have (a generic record boxed at two
## instantiations), which one Swift type could not keep apart.
typed_boxes : TypeTable, List(Named), List(U64) -> Try(List(TypedBox), Str)
typed_boxes = |table, names, roots| {
	var $found = []
	for box in roots.fold([], |so_far, root| boxes_reached(table, so_far, [], root)) {
		repr = table.get(box)
		match (typed_box_name(table, repr), repr) {
			(Ok(name), RocBox(inner)) => {
				shape = table.shape_id(inner)
				match $found.find_first(|known| known.name == name) {
					Ok(known) =>
						if known.shape != shape {
							return Err("SwiftGlue: two opaque boxes would both be `${name}` in Swift, holding different records (a generic record boxed at two instantiations): box a named record of its own for each")
						}
					Err(_) => {
						origin = "the opaque box of `${name}`"
						_ = checked_name(names, name, origin)?
						$found = $found.append({ name, shape, origin })
					}
				}
			}
			_ => {}
		}
	}
	Ok($found)
}

## Each typed box with the symbol of its drop entry: the one provided procedure that takes only
## that box and returns `{}`. A box dropped in Swift without being handed back is freed through
## it (`typed_box_decl`'s `deinit`), so a typed box without one, or with two, fails the generation.
typed_box_droppers : TypeTable, GlueInput, List(TypedBox) -> Try(List({ box : TypedBox, symbol : Str }), Str)
typed_box_droppers = |table, input, boxes| {
	var $found = []
	for box in boxes {
		var $symbols = []
		for entry in input.provides_entries {
			match entry.exported {
				ProvidedProcedure(func) => {
					visible = ArgShape.from_table(table).abi_visible_type_ids(func.args)
					match (visible, table.get(func.ret)) {
						([arg], RocUnit) =>
							if typed_box_name(table, table.get(arg)) == Ok(box.name) {
								$symbols = $symbols.append(entry.ffi_symbol)
							}
						_ => {}
					}
				}
				_ => {}
			}
		}
		match $symbols {
			[symbol] => {
				$found = $found.append({ box, symbol })
			}
			[] => return Err("SwiftGlue: ${box.origin} has no drop entry (a provided procedure taking only it and returning {}): Swift frees one dropped without being handed back through it")
			_ => return Err("SwiftGlue: ${box.origin} has two drop entries (${Str.join_with($symbols, ", ")}): which frees one Swift drops?")
		}
	}
	Ok($found)
}

## `found` with each box `type_id` reaches, through types not in `visiting`, never looking
## inside a box.
boxes_reached : TypeTable, List(U64), List(U64), U64 -> List(U64)
boxes_reached = |table, found, visiting, type_id|
	if visiting.contains(type_id) {
		found
	} else {
		inner = visiting.append(type_id)
		match table.get(type_id) {
			RocBox(_) => if (found.contains(type_id)) found else found.append(type_id)
			RocRecord(_) => table.layout(type_id).record_fields().fold(found, |so_far, field| if (field.is_padding) so_far else boxes_reached(table, so_far, inner, field.type_id))
			RocTagUnion(union) if !is_dict_or_set(union) => table.layout(type_id).tag_layouts().fold(found, |so_far, tag| tag.payload.fold(so_far, |acc, payload| boxes_reached(table, acc, inner, payload)))
			RocList(element) => boxes_reached(table, found, inner, element)
			_ => found
		}
	}

## A typed opaque box's Swift type (`typed_box_name`), nested like a named type. Its pointer and
## its initializer are private to the glue: only the generated code makes one, from what Roc
## returned, and only the generated wrappers hand it back, each taking this type, so the host can
## neither pass it to a C symbol that takes another box nor wrap a raw pointer as one.
typed_box_decl : TypedBox, Str -> Str
typed_box_decl = |box, dropper| {
	(owner, own) = match box.name.split_last(".") {
		Ok({ before, after }) => (Ok(before), after)
		Err(_) => (Err(TopLevel), box.name)
	}
	decl =
		\\/// An opaque box of Roc's `${box.name}`, for the host to hold. Its holder owns it: pass it
		\\/// back to Roc exactly once, which is the only way to release it. Equal when it is the
		\\/// same box. A type of its own, so it cannot be passed where another box is taken: only
		\\/// the glue makes one (from what Roc returned) and reads its pointer (to pass it back).
		\\/// Noncopyable: it moves, and each wrapper that takes it consumes it, so passing it back
		\\/// twice does not compile. One dropped without being handed back is freed through its
		\\/// drop entry (`deinit`), so it goes back to Roc exactly once either way.
		\\struct ${own}: ~Copyable, Hashable, @unchecked Sendable {
		\\    fileprivate let pointer: UnsafeMutableRawPointer
		\\
		\\    fileprivate init(taking box: RocBox?) {
		\\        guard let box else { fatalError("Roc returned a null box") }
		\\        pointer = box
		\\    }
		\\
		\\    /// The box lent to a provided procedure that only reads it (the `lending:` variants): one
		\\    /// more reference, which the call takes, so this holder keeps its own.
		\\    fileprivate func lent() -> UnsafeMutableRawPointer {
		\\        RocCore.retain(RocCore.boxData(pointer))
		\\        return pointer
		\\    }
		\\
		\\    /// The box, handed back to Roc by a wrapper that takes it: its pointer, and this holder
		\\    /// ends without dropping it.
		\\    fileprivate consuming func handedOff() -> UnsafeMutableRawPointer {
		\\        let pointer = self.pointer
		\\        discard self
		\\        return pointer
		\\    }
		\\
		\\    /// Dropped without being handed back: Roc frees it through its drop entry, `${dropper}`,
		\\    /// on the thread that drops it. A host hands every box back; this is the backstop, counted
		\\    /// in debug builds (`RocUnhanded`) so a host's tests can require that it never fired.
		\\    deinit {
		\\        #if DEBUG
		\\            _ = RocUnhanded.freed.add(1, ordering: .relaxed)
		\\        #endif
		\\        ${dropper}(pointer)
		\\    }
		\\}
		\\
	match owner {
		Ok(before) => "\nextension ${before} {\n${indented(decl)}}\n"
		Err(TopLevel) => "\n${decl}"
	}
}

## Refuses an opaque box anywhere but a record field: `where_` names the
## place (a tuple field, a tag payload).
refuse_opaque_box : TypeTable, U64, Str -> Try({}, Str)
refuse_opaque_box = |table, type_id, where_|
	if is_opaque_box(table)(table.get(type_id)) {
		Err("SwiftGlue: an opaque box is supported only as a record field (in ${where_})")
	} else {
		Ok({})
	}

## A record or tuple's C struct in the compiler's committed field order,
## never re-sorted. The compiler (`sortStructFields`, src/layout/store.zig)
## orders a structural record or tuple by alignment class, descending (16,
## 8, pointer-sized (`Str`, `List`, `Box`), 4, 2, 1; so `(Str, U64)` puts
## `_1` first), then by semantic index (a tuple's position; a record's rank
## in name order). A nominal record with an unnamed `_` field keeps its
## declared order and reports its padding as fields. With assertions of its 64-bit size,
## alignment and every member's offset but the first's (C puts the first
## member at 0). A padding field is a byte array under the name the compiler
## gives it (`_pad0`, `_pad1`, …); a zero-sized field has no member. Padding
## the compiler does not report as a field (after the last member, or
## before a member C aligns the same way) is left to C. A member is named
## `c_member` of its field; two fields with one member name fail the
## generation.
record_struct : TypeTable, List(Named), Named -> Try(Str, Str)
record_struct = |table, names, named| {
	name = c_name(named)
	layout = table.layout(named.type_id)
	members = layout.record_fields().keep_if(|f| !f.is_padding and !f.is_zero_sized())
	for field in members {
		match members.find_first(|other| other.name != field.name and c_member(other.name) == c_member(field.name)) {
			Ok(other) => return Err("SwiftGlue: fields `${field.name}` and `${other.name}` of `${named.name}` are both `${c_member(field.name)}` in C")
			Err(_) => {}
		}
	}
	var $fields = ""
	var $asserts = "_Static_assert(sizeof(${name}) == ${layout.size(Pointer64).to_str()}, \"${name} size\");\n_Static_assert(_Alignof(${name}) == ${layout.alignment(Pointer64).to_str()}, \"${name} alignment\");\n"
	for field in layout.record_fields() {
		offset = AbiFieldLayout.offset(field, Pointer64)
		member = if field.is_padding {
			Ok("    uint8_t ${field.name}[${AbiFieldLayout.size(field, Pointer64).to_str()}];\n")
		} else if field.is_zero_sized() {
			Ok("")
		} else {
			c_type(table, names, field.type_id).map_ok(|c| "    ${c} ${c_member(field.name)};\n")
		}
		m = member?
		$fields = Str.concat($fields, m)
		member_name = if (field.is_padding) field.name else c_member(field.name)
		if offset != 0 and !m.is_empty() {
			$asserts = Str.concat($asserts, "_Static_assert(offsetof(${name}, ${member_name}) == ${offset.to_str()}, \"${name}.${member_name} offset\");\n")
		}
	}
	Ok("typedef struct {\n${$fields}} ${name};\n${$asserts}\n")
}

## A provided procedure's C declaration.
extern_decl : TypeTable, List(Named), Str, List(U64), U64 -> Try(Str, Str)
extern_decl = |table, names, symbol, args, ret| {
	var $params = []
	for arg in args {
		$params = $params.append(c_type(table, names, arg)?)
	}
	ret_c = match table.get(ret) {
		RocUnit => "void"
		_ => c_type(table, names, ret)?
	}
	params = if ($params.is_empty()) "void" else Str.join_with($params, ", ")
	Ok("${ret_c} ${symbol}(${params});\n")
}

## The C spelling of an argument, result, field or list element type, or
## the generation error naming a type this glue refuses. A record, tuple or
## tag union is the C type `named_records` named; every list is a `RocList`
## (a list of boxes must be a handle list).
c_type : TypeTable, List(Named), U64 -> Try(Str, Str)
c_type = |table, names, type_id|
	match table.get(type_id) {
		RocU8 => Ok("uint8_t")
		RocU16 => Ok("uint16_t")
		RocU32 => Ok("uint32_t")
		RocU64 => Ok("uint64_t")
		RocI8 => Ok("int8_t")
		RocI16 => Ok("int16_t")
		RocI32 => Ok("int32_t")
		RocI64 => Ok("int64_t")
		RocBool => Ok("bool")
		RocF64 => Ok("double")
		RocDec => Ok("RocDec")
		RocStr => Ok("RocStr")
		RocBox(_) => Ok("RocBox")
		RocList(element) =>
			match table.get(element) {
				RocBox(_) => handle_box(table, "List(Box(_))", element).map_ok(|_| "RocList")
				_ => c_type(table, names, element).map_ok(|_| "RocList")
			}
		RocRecord(_) => Ok(c_name(named_of(table, names, type_id)))
		RocUnit => refused("{}")
		RocF32 => refused("F32")
		RocI128 => refused("I128")
		RocU128 => refused("U128")
		RocErasedCallable(_) => refused("a function")

		## `Dict` and `Set` are refused by name before tag unions are handled.
		RocTagUnion(union) if is_dict_or_set(union) => refused(union.name)
		RocTagUnion(union) if table.is_zero_sized(type_id) => Err("SwiftGlue: `${union.name}`, a tag union of one tag without a payload, holds nothing and is not supported")
		RocTagUnion(_) => Ok(c_name(named_of(table, names, type_id)))
		RocUnknown(name) => refused(name)
		RocU8x16 => refused("U8x16")
		RocI8x16 => refused("I8x16")
		RocU16x8 => refused("U16x8")
		RocI16x8 => refused("I16x8")
		RocU32x4 => refused("U32x4")
		RocI32x4 => refused("I32x4")
		RocU64x2 => refused("U64x2")
		RocI64x2 => refused("I64x2")
	}

refused : Str -> Try(Str, Str)
refused = |type_name| Err("SwiftGlue: ${type_name} is not supported")

## `Str`: bytes, capacity, length (not `RocList`'s order, as the compiler lays it out).
roc_str_decl : Str
roc_str_decl =
	\\/// A Roc `Str`: bytes, then capacity shifted left one bit (low bit set: a
	\\/// seamless slice, and the rest is its allocation pointer), then length (high
	\\/// bit set: a small string, its bytes stored in the struct itself).
	\\typedef struct {
	\\    uint8_t *_Nullable bytes;
	\\    size_t capacity_or_alloc_ptr;
	\\    size_t length;
	\\} RocStr;
	\\_Static_assert(sizeof(RocStr) == 24, "RocStr size");
	\\_Static_assert(offsetof(RocStr, capacity_or_alloc_ptr) == 8, "RocStr.capacity_or_alloc_ptr offset");
	\\_Static_assert(offsetof(RocStr, length) == 16, "RocStr.length offset");
	\\
	\\

## `Dec`: an i128 scaled by 10^18, aligned 16, as the compiler lays it out.
roc_dec_decl : Str
roc_dec_decl =
	\\/// A Roc `Dec`: an i128 scaled by 10^18, as two little-endian words.
	\\typedef struct {
	\\    _Alignas(16) uint64_t lo;
	\\    uint64_t hi;
	\\} RocDec;
	\\_Static_assert(sizeof(RocDec) == 16, "RocDec size");
	\\_Static_assert(_Alignof(RocDec) == 16, "RocDec alignment");
	\\
	\\

swift_prelude : Str
swift_prelude =
	\\//
	\\// Requires `roc_swift_abi.h` (also from glue/SwiftGlue.roc) as the bridging header.
	\\// The glue platform reports no doc comments from the Roc source, so the
	\\// generated types carry none of them.
	\\
	\\

core_prelude : Str
core_prelude =
	\\/// How a list's elements are owned, said once for building and releasing
	\\/// it so the two cannot disagree.
	\\enum RocElements: Sendable {
	\\    /// Elements that hold no references (numbers, records of numbers).
	\\    case plain
	\\    /// Elements that hold references (strings, lists, records holding them).
	\\    /// Roc keeps the element count in the word before the list's refcount,
	\\    /// and releasing the last reference to the list calls `release` on
	\\    /// each element's address.
	\\    case refcounted(release: @Sendable (UnsafeMutableRawPointer) -> Void)
	\\}
	\\
	\\/// One Roc allocation (a list's elements, or a box) and what its last
	\\/// reference releases: each refcounted element, then the allocation, at its
	\\/// start. Every release of a list or box goes through one, and a view keeps
	\\/// the allocation it reads alive with one.
	\\struct RocAnchor: @unchecked Sendable {
	\\    // Unchecked: `data` points into Roc's heap. Roc's refcounts are atomic and
	\\    // an anchor changes them only through the header's atomic helpers, so
	\\    // references may be taken and dropped on any thread; it writes nothing
	\\    // else.
	\\    /// The allocation's data; its refcount word sits just before it.
	\\    let data: UnsafeMutableRawPointer
	\\    /// How many bytes before `data` the allocation starts.
	\\    let header: Int
	\\    /// The alignment the allocation was made with.
	\\    let alignment: Int
	\\    let contents: Contents
	\\
	\\    /// What the last reference releases before freeing the allocation.
	\\    enum Contents: Sendable {
	\\        /// Nothing: the elements hold no references.
	\\        case plain
	\\        /// `count` elements, `stride` bytes apart, each released by `release`.
	\\        case refcounted(count: Int, stride: Int, release: @Sendable (UnsafeMutableRawPointer) -> Void)
	\\
	\\        /// The contents of `count` elements owned as `elements` says.
	\\        init(_ elements: RocElements, count: @autoclosure () -> Int, stride: Int) {
	\\            switch elements {
	\\            case .plain: self = .plain
	\\            case .refcounted(let release): self = .refcounted(count: count(), stride: stride, release: release)
	\\            }
	\\        }
	\\    }
	\\
	\\    /// Take one more reference (static data is left alone).
	\\    func retain() { RocCore.retain(data) }
	\\
	\\    /// Drop one reference. With the last, release the contents and free the
	\\    /// allocation (static data is never the last reference).
	\\    func release() {
	\\        guard RocCore.dropReference(data) else { return }
	\\        if case .refcounted(let count, let stride, let release) = contents {
	\\            for i in 0..<count { release(data + i * stride) }
	\\        }
	\\        roc_dealloc(data - header, alignment)
	\\    }
	\\}
	\\
	\\/// The shared core: building, reading and releasing Roc's heap values with
	\\/// Roc's allocator and refcounts. Everything else in the glue owns values only
	\\/// through it.
	\\///
	\\/// Every heap value is one `roc_alloc(header + data, alignment)` block. The
	\\/// refcount word sits immediately before the data and starts at 1 (unique);
	\\/// a refcount of 0 marks static data, never changed and never freed.
	\\/// Refcounts change only through the header's atomic helpers
	\\/// (`roc_refcount_retain`, `roc_refcount_release`), as Roc's own do, and a
	\\/// block is freed with `roc_dealloc(data - header, alignment)`, the address
	\\/// and alignment it was allocated with.
	\\enum RocCore {
	\\    static let word = MemoryLayout<Int>.size
	\\
	\\    /// The refcount word of the allocation whose data starts at `data`.
	\\    static func refcount(_ data: UnsafeMutableRawPointer) -> UnsafeMutablePointer<Int> {
	\\        (data - word).assumingMemoryBound(to: Int.self)
	\\    }
	\\
	\\    /// Add a reference to the allocation whose data starts at `allocation`
	\\    /// (a big string's bytes, a list's elements, a slice's allocation
	\\    /// pointer). Static data (refcount 0) is left alone.
	\\    static func retain(_ allocation: UnsafeMutableRawPointer) {
	\\        roc_refcount_retain(refcount(allocation))
	\\    }
	\\
	\\    /// Drop a reference to the allocation whose data starts at `data`;
	\\    /// whether that was the last one, so the caller releases what it holds
	\\    /// and frees it. Static data (refcount 0) is never the last reference.
	\\    static func dropReference(_ data: UnsafeMutableRawPointer) -> Bool {
	\\        roc_refcount_release(refcount(data))
	\\    }
	\\
	\\    /// The bytes Roc keeps before a list's elements: the refcount word and,
	\\    /// for refcounted elements, the element-count word before it, padded to
	\\    /// the element alignment (`allocateWithRefcount`, src/builtins/utils.zig).
	\\    static func listHeader(_ elements: RocElements, elementAlignment: Int) -> Int {
	\\        switch elements {
	\\        case .plain: max(word, elementAlignment)
	\\        case .refcounted: max(2 * word, elementAlignment)
	\\        }
	\\    }
	\\
	\\    /// The alignment of a list's allocation.
	\\    static func listAlignment(elementAlignment: Int) -> Int { max(word, elementAlignment) }
	\\
	\\    /// The data of the allocation `l` holds, or nil when it holds none (the
	\\    /// empty list). A seamless slice keeps its allocation's data pointer,
	\\    /// tagged in the low bit, in place of its capacity.
	\\    static func listAllocation(_ l: RocList) -> UnsafeMutableRawPointer? {
	\\        if l.capacity_or_alloc_ptr & 1 != 0 { return UnsafeMutableRawPointer(bitPattern: l.capacity_or_alloc_ptr & ~1) }
	\\        // Roc's release skips a list whose capacity word is 0: it owns nothing.
	\\        return l.capacity_or_alloc_ptr == 0 ? nil : l.elements
	\\    }
	\\
	\\    /// A new list of `count` uninitialized elements, uniquely owned by
	\\    /// whoever receives it, and its elements' start (nil for the empty list,
	\\    /// which allocates nothing). For refcounted elements the element-count
	\\    /// word holds `count`. The capacity, `count` shifted left one bit (the
	\\    /// low bit marks a seamless slice), is never 0 for an allocated list.
	\\    static func allocateList(count: Int, elements: RocElements, elementSize: Int, elementAlignment: Int) -> (RocList, UnsafeMutableRawPointer?) {
	\\        if count == 0 { return (RocList(elements: nil, length: 0, capacity_or_alloc_ptr: 0), nil) }
	\\        let header = listHeader(elements, elementAlignment: elementAlignment)
	\\        let base = roc_alloc(header + count * elementSize, listAlignment(elementAlignment: elementAlignment))
	\\        let data = base + header
	\\        (data - word).storeBytes(of: 1, as: Int.self)
	\\        if case .refcounted = elements { (data - 2 * word).storeBytes(of: count, as: Int.self) }
	\\        return (RocList(elements: data, length: count, capacity_or_alloc_ptr: count << 1), data)
	\\    }
	\\
	\\    /// A new list of `count` elements, uniquely owned by whoever receives
	\\    /// it: `write(at, i)` initializes element `i` at `at`, moving any
	\\    /// reference it stores into the list.
	\\    static func makeList(count: Int, elements: RocElements, elementSize: Int, elementAlignment: Int, write: (UnsafeMutableRawPointer, Int) -> Void) -> RocList {
	\\        let (list, data) = allocateList(count: count, elements: elements, elementSize: elementSize, elementAlignment: elementAlignment)
	\\        if let data {
	\\            for i in 0..<count { write(data + i * elementSize, i) }
	\\        }
	\\        return list
	\\    }
	\\
	\\    /// Calls `read(at, i)` for each element of `l` in order (a seamless
	\\    /// slice reads its own window). Reading never changes ownership.
	\\    static func readList(_ l: RocList, elementSize: Int, read: (UnsafeRawPointer, Int) -> Void) {
	\\        guard let elements = l.elements else { return }
	\\        for i in 0..<l.length { read(UnsafeRawPointer(elements + i * elementSize), i) }
	\\    }
	\\
	\\    /// The allocation `l` holds, or nil when it holds none (the empty
	\\    /// list). Its last reference releases every refcounted element of the
	\\    /// whole allocation: `length` of them for a list, and for a seamless
	\\    /// slice the count in the word before the refcount (that word is stale
	\\    /// on a list Roc grew).
	\\    static func listAnchor(_ l: RocList, elements: RocElements, elementSize: Int, elementAlignment: Int) -> RocAnchor? {
	\\        guard let data = listAllocation(l) else { return nil }
	\\        return RocAnchor(
	\\            data: data, header: listHeader(elements, elementAlignment: elementAlignment),
	\\            alignment: listAlignment(elementAlignment: elementAlignment),
	\\            contents: RocAnchor.Contents(elements, count: l.capacity_or_alloc_ptr & 1 != 0 ? (data - 2 * word).load(as: Int.self) : l.length, stride: elementSize))
	\\    }
	\\
	\\    /// Release the caller's reference to `l` (its `listAnchor`); with the
	\\    /// last one, its elements are released and the allocation is freed.
	\\    /// Do not use `l` afterwards.
	\\    static func releaseList(_ l: RocList, elements: RocElements, elementSize: Int, elementAlignment: Int) {
	\\        listAnchor(l, elements: elements, elementSize: elementSize, elementAlignment: elementAlignment)?.release()
	\\    }
	\\
	\\    /// A new list holding `items`, each built as a `C` element by `make`
	\\    /// (which moves any reference it makes into the list), uniquely owned
	\\    /// by whoever receives it. `C` is the element's C type, whose stride
	\\    /// and alignment are Roc's.
	\\    static func makeArray<Element, C>(_ items: [Element], as _: C.Type, elements: RocElements, _ make: (Element) -> C) -> RocList {
	\\        makeList(count: items.count, elements: elements, elementSize: MemoryLayout<C>.stride, elementAlignment: MemoryLayout<C>.alignment) { at, i in
	\\            _ = at.initializeMemory(as: C.self, to: make(items[i]))
	\\        }
	\\    }
	\\
	\\    /// A copy of `l`'s elements, each `C` element copied by `read`.
	\\    /// Reading never changes ownership.
	\\    static func readArray<C, Element>(_ l: RocList, as _: C.Type, _ read: (C) -> Element) -> [Element] {
	\\        var out: [Element] = []
	\\        out.reserveCapacity(l.length)
	\\        readList(l, elementSize: MemoryLayout<C>.stride) { at, _ in out.append(read(at.load(as: C.self))) }
	\\        return out
	\\    }
	\\
	\\    /// `releaseList` for a list of `C` elements.
	\\    static func releaseArray<C>(_ l: RocList, as _: C.Type, elements: RocElements) {
	\\        releaseList(l, elements: elements, elementSize: MemoryLayout<C>.stride, elementAlignment: MemoryLayout<C>.alignment)
	\\    }
	\\}
	\\
	\\extension RocList {
	\\    /// The empty list, with no allocation.
	\\    static var empty: RocList { RocList(elements: nil, length: 0, capacity_or_alloc_ptr: 0) }
	\\
	\\    /// A new `List(U8)` holding `bytes`, uniquely owned by whoever receives it.
	\\    static func ownedBytes(_ bytes: [UInt8]) -> RocList {
	\\        let (list, data) = RocCore.allocateList(count: bytes.count, elements: .plain, elementSize: 1, elementAlignment: 1)
	\\        if let data { bytes.withUnsafeBytes { data.copyMemory(from: $0.baseAddress!, byteCount: bytes.count) } }
	\\        return list
	\\    }
	\\
	\\    /// A copy of a `List(U8)`'s bytes. Reading never changes ownership; a
	\\    /// seamless slice reads its own window.
	\\    var bytes: [UInt8] {
	\\        guard let base = elements, length > 0 else { return [] }
	\\        return Array(UnsafeBufferPointer(start: base.assumingMemoryBound(to: UInt8.self), count: length))
	\\    }
	\\
	\\    /// Whether this list is a seamless slice into another allocation.
	\\    var isSeamlessSlice: Bool { capacity_or_alloc_ptr & 1 != 0 }
	\\
	\\    /// Release the host's one reference to a `List(U8)` it owns (a hosted
	\\    /// function's list argument, or a list a provided procedure returned).
	\\    /// Do not use the list afterwards.
	\\    func releaseBytes() {
	\\        RocCore.releaseList(self, elements: .plain, elementSize: 1, elementAlignment: 1)
	\\    }
	\\}
	\\

## The core's `Str` half, emitted when a signature reaches `Str` (the header
## declares `RocStr` only then).
str_core : Str
str_core =
	\\
	\\extension RocCore {
	\\    /// The longest string stored in the `RocStr` itself.
	\\    static let smallStrCapacity = MemoryLayout<RocStr>.size - 1
	\\
	\\    /// Whether `s` is small: its bytes are in the struct, and the last byte
	\\    /// (the high byte of `length`) is `0x80 | length`.
	\\    static func isSmall(_ s: RocStr) -> Bool { s.length < 0 }
	\\
	\\    /// A new Roc string holding `s`, uniquely owned by whoever receives it.
	\\    /// Up to 23 bytes it is small (no allocation; the empty string is
	\\    /// `{ nil, 0, Int.min }`); otherwise one allocation, a refcount word then
	\\    /// the bytes, with the capacity (the length) shifted left one bit.
	\\    static func makeStr(_ s: String) -> RocStr {
	\\        var utf8 = s.utf8CString
	\\        utf8.removeLast()
	\\        let n = utf8.count
	\\        if n <= smallStrCapacity {
	\\            var out = RocStr(bytes: nil, capacity_or_alloc_ptr: 0, length: 0)
	\\            withUnsafeMutableBytes(of: &out) { raw in
	\\                utf8.withUnsafeBytes { raw.copyMemory(from: $0) }
	\\                raw[smallStrCapacity] = 0x80 | UInt8(n)
	\\            }
	\\            return out
	\\        }
	\\        let data = roc_alloc(word + n, word) + word
	\\        (data - word).storeBytes(of: 1, as: Int.self)
	\\        utf8.withUnsafeBytes { data.copyMemory(from: $0.baseAddress!, byteCount: n) }
	\\        return RocStr(bytes: data.assumingMemoryBound(to: UInt8.self), capacity_or_alloc_ptr: n << 1, length: n)
	\\    }
	\\
	\\    /// A copy of `s` as a Swift string. Reading never changes ownership.
	\\    static func readStr(_ s: RocStr) -> String {
	\\        if isSmall(s) {
	\\            return withUnsafeBytes(of: s) { raw in
	\\                String(decoding: raw.prefix(Int(raw[smallStrCapacity] & 0x7f)), as: UTF8.self)
	\\            }
	\\        }
	\\        guard let bytes = s.bytes else { return "" }
	\\        return String(decoding: UnsafeBufferPointer(start: bytes, count: s.length), as: UTF8.self)
	\\    }
	\\
	\\    /// The data of the allocation `s` holds, or nil for a small string or one
	\\    /// whose capacity word is 0. A seamless slice keeps its allocation's data
	\\    /// pointer, tagged in the low bit, in place of its capacity.
	\\    static func strAllocation(_ s: RocStr) -> UnsafeMutableRawPointer? {
	\\        if isSmall(s) { return nil }
	\\        // Roc's release skips a string whose capacity word is 0: it owns nothing.
	\\        if s.capacity_or_alloc_ptr == 0 { return nil }
	\\        if s.capacity_or_alloc_ptr & 1 != 0 { return UnsafeMutableRawPointer(bitPattern: s.capacity_or_alloc_ptr & ~1) }
	\\        return s.bytes.map { UnsafeMutableRawPointer($0) }
	\\    }
	\\
	\\    /// Release the caller's reference to `s`, freeing it with the last one.
	\\    /// Small strings and static data need nothing. Do not use `s` afterwards.
	\\    static func releaseStr(_ s: RocStr) {
	\\        guard let data = strAllocation(s), dropReference(data) else { return }
	\\        roc_dealloc(data - word, word)
	\\    }
	\\}
	\\

## The core's `Dec` half, emitted when a signature reaches `Dec` (with
## `import Foundation` for `Decimal`).
dec_core : Str
dec_core =
	\\
	\\extension RocCore {
	\\    /// `d` as a `Decimal`, exactly: Roc's `Dec` is an i128 scaled by 10^18.
	\\    static func readDec(_ d: RocDec) -> Decimal {
	\\        let scaled = Int128(Int64(bitPattern: d.hi)) << 64 | Int128(d.lo)
	\\        let magnitude = scaled.magnitude
	\\        var mantissa: (UInt16, UInt16, UInt16, UInt16, UInt16, UInt16, UInt16, UInt16) = (0, 0, 0, 0, 0, 0, 0, 0)
	\\        var length: UInt32 = 0
	\\        withUnsafeMutableBytes(of: &mantissa) { words in
	\\            for i in 0..<8 {
	\\                let word = UInt16(truncatingIfNeeded: magnitude >> (16 * i))
	\\                words.storeBytes(of: word, toByteOffset: 2 * i, as: UInt16.self)
	\\                if word != 0 { length = UInt32(i + 1) }
	\\            }
	\\        }
	\\        let significand = Decimal(_exponent: 0, _length: length, _isNegative: 0, _isCompact: 0, _reserved: 0, _mantissa: mantissa)
	\\        return Decimal(sign: scaled < 0 ? .minus : .plus, exponent: -18, significand: significand)
	\\    }
	\\
	\\    /// `d` as a Roc `Dec`, through its integer digits. A `Decimal` that `Dec`
	\\    /// cannot hold exactly (beyond i128 once scaled, more than 18 fraction
	\\    /// digits, or NaN) is a programming error and stops the program.
	\\    static func makeDec(_ d: Decimal) -> RocDec {
	\\        guard !d.isNaN else { fatalError("Roc Dec: " + String(describing: d) + " is not a number") }
	\\        var magnitude: UInt128 = 0
	\\        withUnsafeBytes(of: d._mantissa) { words in
	\\            for i in (0..<Int(d._length)).reversed() {
	\\                magnitude = magnitude << 16 | UInt128(words.load(fromByteOffset: 2 * i, as: UInt16.self))
	\\            }
	\\        }
	\\        var exponent = Int(d._exponent) + 18
	\\        while exponent < 0 {
	\\            guard magnitude % 10 == 0 else { fatalError("Roc Dec: " + String(describing: d) + " has more than 18 fraction digits") }
	\\            magnitude /= 10
	\\            exponent += 1
	\\        }
	\\        while exponent > 0 && magnitude != 0 {
	\\            let (next, overflow) = magnitude.multipliedReportingOverflow(by: 10)
	\\            guard !overflow else { fatalError("Roc Dec: " + String(describing: d) + " is beyond Dec's range") }
	\\            magnitude = next
	\\            exponent -= 1
	\\        }
	\\        let negative = d._isNegative != 0 && magnitude != 0
	\\        guard magnitude <= (negative ? Int128.min.magnitude : UInt128(Int128.max)) else {
	\\            fatalError("Roc Dec: " + String(describing: d) + " is beyond Dec's range")
	\\        }
	\\        let scaled = negative ? Int128(truncatingIfNeeded: 0 &- magnitude) : Int128(magnitude)
	\\        return RocDec(lo: UInt64(truncatingIfNeeded: scaled), hi: UInt64(truncatingIfNeeded: scaled >> 64))
	\\    }
	\\}
	\\

## An opaque box of an anonymous record, for the host to hold. Emitted when a signature
## reaches one (a box of a named record has a type of its own, `typed_box_decl`).
## The count of typed boxes freed by their `deinit` (debug builds), emitted when there are typed
## boxes.
unhanded_core : Str
unhanded_core =
	\\
	\\#if DEBUG
	\\    import Synchronization
	\\
	\\    /// Debug builds: how many typed boxes their `deinit` freed, dropped without being handed back
	\\    /// to Roc. The backstop firing is a host's mistake, so a host's tests require it to stay 0.
	\\    enum RocUnhanded {
	\\        static let freed = Atomic<Int>(0)
	\\    }
	\\#endif
	\\

## The core's list half for noncopyable elements, emitted when a signature reaches a list of
## them: `RocMoving`, a list whose elements move, read and made as `readArray` and `makeArray`
## do an array. (Swift's `UniqueArray` would do, but it needs iOS and macOS 27.)
moving_core : Str
moving_core =
	\\
	\\/// A list whose elements move (a typed box, or a value holding one), in Roc's order. The host
	\\/// hands each element on once: `moveEach` moves every one into its body and ends the list.
	\\/// One dropped whole drops its elements, and a typed box among them is freed, as a dropped box is.
	\\struct RocMoving<Element: ~Copyable>: ~Copyable {
	\\    private let elements: UnsafeMutablePointer<Element>
	\\    /// How many elements it holds.
	\\    let count: Int
	\\
	\\    /// Takes `count` elements already in place at `elements`, which it frees.
	\\    fileprivate init(taking elements: UnsafeMutablePointer<Element>, count: Int) {
	\\        self.elements = elements
	\\        self.count = count
	\\    }
	\\
	\\    /// Whether it holds none.
	\\    var isEmpty: Bool { count == 0 }
	\\
	\\    /// Each element moved into `body`, in order; the list ends with it.
	\\    consuming func moveEach(_ body: (consuming Element) -> Void) {
	\\        let (elements, count) = (self.elements, self.count)
	\\        discard self
	\\        for i in 0..<count { body((elements + i).move()) }
	\\        elements.deallocate()
	\\    }
	\\
	\\    deinit {
	\\        elements.deinitialize(count: count)
	\\        elements.deallocate()
	\\    }
	\\}
	\\
	\\extension RocMoving: @unchecked Sendable where Element: Sendable & ~Copyable {}
	\\
	\\extension RocCore {
	\\    /// `readArray` for elements that move: each `C` element read by `read`, in order. Each typed
	\\    /// box moves out to its element (`taking:`), so the list's release afterwards frees only its
	\\    /// storage and the elements' other references.
	\\    static func readMoving<C, Element: ~Copyable>(_ l: RocList, as _: C.Type, _ read: (C) -> Element) -> RocMoving<Element> {
	\\        let elements = UnsafeMutablePointer<Element>.allocate(capacity: l.length)
	\\        readList(l, elementSize: MemoryLayout<C>.stride) { at, i in (elements + i).initialize(to: read(at.load(as: C.self))) }
	\\        return RocMoving(taking: elements, count: l.length)
	\\    }
	\\
	\\    /// `makeArray` for elements that move: `items` is consumed, each element by `make`, in order.
	\\    static func makeMoving<Element: ~Copyable, C>(_ items: consuming RocMoving<Element>, as _: C.Type, elements: RocElements, _ make: (consuming Element) -> C) -> RocList {
	\\        let stride = MemoryLayout<C>.stride
	\\        let (list, data) = allocateList(count: items.count, elements: elements, elementSize: stride, elementAlignment: MemoryLayout<C>.alignment)
	\\        var at = data
	\\        items.moveEach { item in
	\\            // A list with an element has data.
	\\            _ = at!.initializeMemory(as: C.self, to: make(item))
	\\            at = at! + stride
	\\        }
	\\        return list
	\\    }
	\\}
	\\

opaque_box_core : Str
opaque_box_core =
	\\/// An opaque box Roc returned in a record field. Its holder owns it: pass it back to Roc
	\\/// exactly once, which is the only way to release it. Equal when it is the same box.
	\\public struct RocOpaqueBox: Hashable, @unchecked Sendable {
	\\    public let pointer: UnsafeMutableRawPointer
	\\
	\\    public init(taking box: RocBox?) {
	\\        guard let box else { fatalError("Roc returned a null box") }
	\\        pointer = box
	\\    }
	\\
	\\    /// The box lent to a provided procedure that only reads it (the `lending:` variants):
	\\    /// one more reference, which the call takes, so this holder keeps its own and passes
	\\    /// the box back later as usual. While Roc shares the box, what it hands out of it (a
	\\    /// list in its model, say) is shared too, never moved out. Private to the glue, so no
	\\    /// second owned reference reaches host code as a raw pointer.
	\\    fileprivate func lent() -> UnsafeMutableRawPointer {
	\\        RocCore.retain(RocCore.boxData(pointer))
	\\        return pointer
	\\    }
	\\}
	\\

## The core's box half, emitted when a signature reaches a recursive tag
## union (each recursive occurrence in a payload is a box).
box_core : Str
box_core =
	\\
	\\extension RocCore {
	\\    // A box (`Box(T)`, as each recursive occurrence in a tag union's
	\\    // payload is) is one allocation holding a whole `C` value, laid out as a
	\\    // list of one element: its contents are owned as a list's elements are
	\\    // (`RocElements`), the header is a list's (the refcount word before the
	\\    // data, and for refcounted contents one more word before it, padded to
	\\    // the value's alignment), and so is the allocation's alignment.
	\\
	\\    /// The data of `box`. Roc may keep tag bits in a box pointer's low
	\\    /// 3 bits; the data is 8-aligned, so they are masked off.
	\\    static func boxData(_ box: RocBox?) -> UnsafeMutableRawPointer {
	\\        // A box Roc or this core made is never null.
	\\        UnsafeMutableRawPointer(bitPattern: UInt(bitPattern: box) & ~7)!
	\\    }
	\\
	\\    /// A new box holding `value` (moving any reference it holds into the
	\\    /// box), uniquely owned by whoever receives it.
	\\    static func makeBox<C>(_ value: C, contents: RocElements) -> RocBox {
	\\        let alignment = MemoryLayout<C>.alignment
	\\        let header = listHeader(contents, elementAlignment: alignment)
	\\        let base = roc_alloc(header + MemoryLayout<C>.size, listAlignment(elementAlignment: alignment))
	\\        base.initializeMemory(as: UInt8.self, repeating: 0, count: header)
	\\        let data = base + header
	\\        (data - word).storeBytes(of: 1, as: Int.self)
	\\        data.initializeMemory(as: C.self, to: value)
	\\        return data
	\\    }
	\\
	\\    /// The `C` value `box` holds. Reading never changes ownership.
	\\    static func readBox<C>(_ box: RocBox?, as _: C.Type) -> C {
	\\        boxData(box).load(as: C.self)
	\\    }
	\\
	\\    /// The allocation `box` holds: a list of one `C` element.
	\\    static func boxAnchor<C>(_ box: RocBox?, as _: C.Type, contents: RocElements) -> RocAnchor {
	\\        let alignment = MemoryLayout<C>.alignment
	\\        return RocAnchor(
	\\            data: boxData(box), header: listHeader(contents, elementAlignment: alignment),
	\\            alignment: listAlignment(elementAlignment: alignment),
	\\            contents: RocAnchor.Contents(contents, count: 1, stride: MemoryLayout<C>.stride))
	\\    }
	\\
	\\    /// Release the caller's reference to `box` (its `boxAnchor`). With the
	\\    /// last one, its refcounted contents are released and the allocation
	\\    /// is freed at its start. Do not use `box` afterwards.
	\\    static func releaseBox<C>(_ box: RocBox?, as _: C.Type, contents: RocElements) {
	\\        boxAnchor(box, as: C.self, contents: contents).release()
	\\    }
	\\}
	\\

## The view layer's core, emitted when the glue declares a view: the
## `RocViewElement` protocol, the scalars' conformances and `RocListView`.
view_core : Str
view_core =
	\\
	\\// Views: Roc's values read in place instead of copied. Each view is a class
	\\// holding exactly one Roc reference to the allocation it reads, taken in
	\\// `init` and dropped in `deinit`, so a view never outlives its data, and a
	\\// view it hands out (an element, a field, a payload) takes a reference of
	\\// its own and may outlive it. What a view holds:
	\\// - a string view, the string's allocation (a seamless slice's is the one
	\\//   it points into; a small string has none, and the view keeps its 24
	\\//   bytes);
	\\// - a list view, the list's allocation (a slice's whole allocation; the
	\\//   empty list has none);
	\\// - a record or tag union view, the allocation the value sits in: a list's
	\\//   elements for an element, a recursive union's box for a payload, and
	\\//   for a value a procedure returns, a box the view takes it into (a value
	\\//   returned by value has no allocation of its own). A field or payload
	\\//   that is a record or union is a view of the same allocation; one that
	\\//   is a string or list is a view of its own.
	\\// Roc's refcounts are atomic and views change them only through the
	\\// header's atomic helpers, so views are `Sendable`.
	\\
	\\/// A type a view reads Roc's values as: a scalar, `Decimal`, or a view.
	\\protocol RocViewElement: Sendable {
	\\    /// The value's C type, whose stride and alignment are Roc's.
	\\    associatedtype RocValue
	\\    /// How a list of these values owns them.
	\\    static var rocElements: RocElements { get }
	\\    /// The value at `at`, inside the allocation `anchor`; a view takes its
	\\    /// own reference to it.
	\\    static func rocView(at: UnsafeRawPointer, in anchor: RocAnchor) -> Self
	\\    /// The value of `value`, a Roc value the caller owns, which moves into
	\\    /// the view.
	\\    static func rocView(owning value: RocValue) -> Self
	\\}
	\\
	\\extension RocViewElement {
	\\    /// Moves `value` into a new box, so the view has an allocation to hold.
	\\    static func rocView(owning value: RocValue) -> Self {
	\\        let box = RocCore.makeBox(value, contents: rocElements)
	\\        let view = rocView(boxed: box)
	\\        releaseBox(box)
	\\        return view
	\\    }
	\\
	\\    /// The value `box` holds, a view holding the box.
	\\    static func rocView(boxed box: RocBox?) -> Self {
	\\        rocView(at: RocCore.boxData(box), in: RocCore.boxAnchor(box, as: RocValue.self, contents: rocElements))
	\\    }
	\\
	\\    /// Release the caller's reference to `box`, a box of this value.
	\\    static func releaseBox(_ box: RocBox?) {
	\\        RocCore.releaseBox(box, as: RocValue.self, contents: rocElements)
	\\    }
	\\}
	\\
	\\/// A scalar, read as itself.
	\\protocol RocScalarView: RocViewElement where RocValue == Self {}
	\\
	\\extension RocScalarView {
	\\    static var rocElements: RocElements { .plain }
	\\    static func rocView(at: UnsafeRawPointer, in _: RocAnchor) -> Self { at.load(as: Self.self) }
	\\    static func rocView(owning value: Self) -> Self { value }
	\\}
	\\
	\\extension UInt8: RocScalarView {}
	\\extension UInt16: RocScalarView {}
	\\extension UInt32: RocScalarView {}
	\\extension UInt64: RocScalarView {}
	\\extension Int8: RocScalarView {}
	\\extension Int16: RocScalarView {}
	\\extension Int32: RocScalarView {}
	\\extension Int64: RocScalarView {}
	\\extension Bool: RocScalarView {}
	\\extension Double: RocScalarView {}
	\\
	\\/// A Roc list read in place: its elements are read on access (an element
	\\/// view takes a reference of its own). It holds one reference to the
	\\/// list's allocation.
	\\final class RocListView<Element: RocViewElement>: RandomAccessCollection, RocViewElement, @unchecked Sendable {
	\\    // Unchecked: it reads Roc's heap through raw pointers, kept alive by its
	\\    // one reference; Roc's refcounts are atomic and nothing writes a list
	\\    // the view reads.
	\\    private let rocList: RocList
	\\    private let rocAnchor: RocAnchor?
	\\
	\\    /// A view of `l`, taking its own reference (the caller keeps its own).
	\\    init(_ l: RocList) {
	\\        rocList = l
	\\        rocAnchor = RocCore.listAnchor(l, elements: Element.rocElements, elementSize: MemoryLayout<Element.RocValue>.stride, elementAlignment: MemoryLayout<Element.RocValue>.alignment)
	\\        rocAnchor?.retain()
	\\    }
	\\
	\\    deinit { rocAnchor?.release() }
	\\
	\\    var startIndex: Int { 0 }
	\\    var endIndex: Int { rocList.length }
	\\
	\\    subscript(position: Int) -> Element {
	\\        precondition(position >= 0 && position < rocList.length, "RocListView index out of range")
	\\        // A list with an element has elements, and an allocation holding them.
	\\        return Element.rocView(at: UnsafeRawPointer(rocList.elements!) + position * MemoryLayout<Element.RocValue>.stride, in: rocAnchor!)
	\\    }
	\\
	\\    static var rocElements: RocElements {
	\\        .refcounted { RocCore.releaseList($0.load(as: RocList.self), elements: Element.rocElements, elementSize: MemoryLayout<Element.RocValue>.stride, elementAlignment: MemoryLayout<Element.RocValue>.alignment) }
	\\    }
	\\
	\\    static func rocView(at: UnsafeRawPointer, in _: RocAnchor) -> RocListView { RocListView(at.load(as: RocList.self)) }
	\\
	\\    static func rocView(owning value: RocList) -> RocListView {
	\\        let view = RocListView(value)
	\\        RocCore.releaseList(value, elements: Element.rocElements, elementSize: MemoryLayout<Element.RocValue>.stride, elementAlignment: MemoryLayout<Element.RocValue>.alignment)
	\\        return view
	\\    }
	\\}
	\\

## The view core's `Str` half, emitted with it when a signature reaches `Str`.
str_view_core : Str
str_view_core =
	\\
	\\/// A Roc `Str` read in place. It holds one reference to the string's
	\\/// allocation; a small string has none, and the view keeps its bytes.
	\\final class RocStrView: RocViewElement, @unchecked Sendable {
	\\    // Unchecked: it reads Roc's heap through a raw pointer, kept alive by its
	\\    // one reference; Roc's refcounts are atomic and nothing writes a string
	\\    // the view reads.
	\\    private let rocStr: RocStr
	\\
	\\    /// A view of `s`, taking its own reference (the caller keeps its own).
	\\    init(_ s: RocStr) {
	\\        rocStr = s
	\\        if let allocation = RocCore.strAllocation(s) { RocCore.retain(allocation) }
	\\    }
	\\
	\\    deinit { RocCore.releaseStr(rocStr) }
	\\
	\\    static var rocElements: RocElements { .refcounted { RocCore.releaseStr($0.load(as: RocStr.self)) } }
	\\
	\\    static func rocView(at: UnsafeRawPointer, in _: RocAnchor) -> RocStrView { RocStrView(at.load(as: RocStr.self)) }
	\\
	\\    static func rocView(owning value: RocStr) -> RocStrView {
	\\        let view = RocStrView(value)
	\\        RocCore.releaseStr(value)
	\\        return view
	\\    }
	\\
	\\    /// The UTF-8 bytes, read in place (a small string's from the view).
	\\    var utf8: Bytes { Bytes(view: self) }
	\\
	\\    /// Calls `body` with the UTF-8 bytes in place, valid during the call.
	\\    func withUTF8<R>(_ body: (UnsafeBufferPointer<UInt8>) throws -> R) rethrows -> R {
	\\        if RocCore.isSmall(rocStr) {
	\\            return try withUnsafeBytes(of: rocStr) { raw in
	\\                try body(UnsafeBufferPointer(rebasing: raw.bindMemory(to: UInt8.self).prefix(Int(raw[RocCore.smallStrCapacity] & 0x7f))))
	\\            }
	\\        }
	\\        return try body(UnsafeBufferPointer(start: rocStr.bytes, count: rocStr.length))
	\\    }
	\\
	\\    /// A string view's UTF-8 bytes, which keep the view alive.
	\\    struct Bytes: RandomAccessCollection, Sendable {
	\\        let view: RocStrView
	\\        var startIndex: Int { 0 }
	\\        var endIndex: Int { view.withUTF8 { $0.count } }
	\\        subscript(position: Int) -> UInt8 {
	\\            view.withUTF8 { bytes in
	\\                precondition(position >= 0 && position < bytes.count, "RocStrView.Bytes index out of range")
	\\                return bytes[position]
	\\            }
	\\        }
	\\        func withContiguousStorageIfAvailable<R>(_ body: (UnsafeBufferPointer<UInt8>) throws -> R) rethrows -> R? {
	\\            try view.withUTF8(body)
	\\        }
	\\    }
	\\}
	\\
	\\extension String {
	\\    /// A copy of the string `view` reads.
	\\    init(_ view: RocStrView) { self = view.withUTF8 { String(decoding: $0, as: UTF8.self) } }
	\\}
	\\

## The view core's `Dec` half, emitted with it when a signature reaches `Dec`.
dec_view_core : Str
dec_view_core =
	\\
	\\extension Decimal: RocViewElement {
	\\    static var rocElements: RocElements { .plain }
	\\    static func rocView(at: UnsafeRawPointer, in _: RocAnchor) -> Decimal { RocCore.readDec(at.load(as: RocDec.self)) }
	\\    static func rocView(owning value: RocDec) -> Decimal { RocCore.readDec(value) }
	\\}
	\\

## The memo inputs' core, emitted when the glue declares a type: `RocMemoInput`, `RocOwned`
## and the comparison of a list's words.
memo_core : Str
memo_core =
	\\
	\\// Memo inputs: for every record, tuple and tag union the glue declares, a Roc value a host
	\\// holds (`RocOwned`) and a comparison of two values by their memory (`sameMemory`), so a
	\\// host can tell whether a memo's input moved without reading it. Both walk the generated
	\\// layout, field by field, as the header's structs are written.
	\\
	\\/// The key to a memo input's layout functions, which take raw C values: only this file
	\\/// can make one, so only the glue calls them, and a host holds and compares values only
	\\/// through `RocOwned`.
	\\struct RocMemoKey: Sendable {
	\\    fileprivate init() {}
	\\}
	\\
	\\/// A type whose Roc values a host can hold (`RocOwned`) and compare by memory
	\\/// (`sameMemory`): each record, tuple and tag union the glue declares (a `Try`'s namespace
	\\/// stands for it), except one holding a box of a type the glue names no C type for.
	\\protocol RocMemoInput {
	\\    /// The C type of a value.
	\\    associatedtype RocValue
	\\    /// Whether `a` and `b` are the same memory, field by field in the generated layout:
	\\    /// numbers and tags by value (`F64` by its bits), `Str`, `List` and `Box` by their
	\\    /// pointer, length and capacity words, a small `Str` by its text, a tag union by its tag
	\\    /// and then that tag's payloads. Padding, and the bytes after a small string's text, are
	\\    /// skipped.
	\\    static func rocSameMemory(_ a: RocValue, _ b: RocValue, _: RocMemoKey) -> Bool
	\\    /// Calls `visit` with the data of each allocation `value` holds directly (a big
	\\    /// string's, a list's, a box's; static data included), its refcount word just before.
	\\    static func rocAllocations(_ value: RocValue, _: RocMemoKey, _ visit: (UnsafeMutableRawPointer) -> Void)
	\\    /// Drops `value`'s one reference to each allocation it holds directly. With the last,
	\\    /// the allocation's contents go too, a box's included.
	\\    static func rocRelease(_ value: RocValue, _: RocMemoKey)
	\\}
	\\
	\\extension RocMemoInput {
	\\    /// Whether `a` and `b` are the same memory (`rocSameMemory`). While one is held, equal
	\\    /// memory is the same value: nothing reachable from it can be freed, so no new value
	\\    /// takes its address, nor changed in place, as its refcount is above 1. Unequal memory
	\\    /// may still be an equal value (an equal list built again).
	\\    static func sameMemory(_ a: borrowing RocOwned<Self>, _ b: borrowing RocOwned<Self>) -> Bool {
	\\        rocSameMemory(a.rocValue, b.rocValue, RocMemoKey())
	\\    }
	\\}
	\\
	\\/// A Roc value its holder owns: exactly one reference to each allocation the value holds,
	\\/// dropped in `deinit`. It is noncopyable, so its bytes cannot be copied out and the
	\\/// reference let go, and its value is private to the glue. Only the glue makes one, from
	\\/// a result Roc just handed over (`Roc.<procedure>Owned`), so no one else holds its
	\\/// references. The glue changes refcounts atomically, so it may go on any thread whose
	\\/// `roc_dealloc` is safe there.
	\\struct RocOwned<Input: RocMemoInput>: ~Copyable {
	\\    fileprivate let rocValue: Input.RocValue
	\\
	\\    /// Takes `rocValue`, a Roc value a provided procedure just returned: its references
	\\    /// move here.
	\\    fileprivate init(taking rocValue: Input.RocValue) {
	\\        self.rocValue = rocValue
	\\    }
	\\
	\\    /// Holds `rocValue`, a Roc value someone else owns (a held value's payload): one more
	\\    /// reference to each allocation it holds directly.
	\\    fileprivate init(retaining rocValue: Input.RocValue) {
	\\        Input.rocAllocations(rocValue, RocMemoKey()) { RocCore.retain($0) }
	\\        self.rocValue = rocValue
	\\    }
	\\
	\\    deinit { Input.rocRelease(rocValue, RocMemoKey()) }
	\\
	\\    /// A second owner of the same memory: one more reference to each allocation.
	\\    func retained() -> RocOwned<Input> {
	\\        RocOwned(retaining: rocValue)
	\\    }
	\\
	\\    /// For tests: the refcount of each allocation the value holds directly, in layout order
	\\    /// (0 for static data).
	\\    var rocRefcounts: [Int] {
	\\        var out: [Int] = []
	\\        Input.rocAllocations(rocValue, RocMemoKey()) { out.append(RocCore.refcount($0).pointee) }
	\\        return out
	\\    }
	\\}
	\\
	\\extension RocCore {
	\\    /// Whether `a` and `b` are the same list: elements, length and capacity words.
	\\    static func sameMemory(_ a: RocList, _ b: RocList) -> Bool {
	\\        a.elements == b.elements && a.length == b.length && a.capacity_or_alloc_ptr == b.capacity_or_alloc_ptr
	\\    }
	\\}
	\\

## The memo core's `Str` half, emitted with it when a signature reaches `Str`.
memo_str_core : Str
memo_str_core =
	\\
	\\extension RocCore {
	\\    /// Whether `a` and `b` are the same string: a big one's bytes, capacity and length
	\\    /// words; a small one's text and its length byte, not the bytes after the text (Roc
	\\    /// may leave them unset).
	\\    static func sameMemory(_ a: RocStr, _ b: RocStr) -> Bool {
	\\        switch (isSmall(a), isSmall(b)) {
	\\        case (true, true):
	\\            return withUnsafeBytes(of: a) { a in
	\\                withUnsafeBytes(of: b) { b in
	\\                    a[smallStrCapacity] == b[smallStrCapacity] && a.prefix(Int(a[smallStrCapacity] & 0x7f)).elementsEqual(b.prefix(Int(b[smallStrCapacity] & 0x7f)))
	\\                }
	\\            }
	\\        case (false, false):
	\\            return a.bytes == b.bytes && a.capacity_or_alloc_ptr == b.capacity_or_alloc_ptr && a.length == b.length
	\\        case (true, false), (false, true):
	\\            return false
	\\        }
	\\    }
	\\}
	\\

values_prelude : Str
values_prelude =
	\\
	\\// The value layer: one plain Swift type per record, tuple and tag union (a
	\\// `Try` is `Result`), copied in from Roc's value (`init(rocValue:)`), made
	\\// into a new Roc value (`makeRoc`,
	\\// which allocates with Roc's allocator for Roc to own) and releasing a Roc
	\\// value the caller owns (`release`). Properties are in field-name order (the
	\\// glue platform does not report source order); a tuple's `_0`, `_1` are
	\\// `f0`, `f1`.
	\\

## A type as a plain Swift value: its Swift type, the Swift spelling of its C
## type, how to copy a C value in (`read`), how to make a new C value that
## whoever receives it owns (`make`), and whether a C value holds references
## the owner releases.
Value : { swift : Str, c : Str, read : Str -> Str, make : Str -> Str, release : Release }

## A plain value holds no references; a refcounted one is released by the
## statement `release` builds from the expression for the C value.
Release : [Plain, Refcounted(Str -> Str)]

## The value layer's view of `type_id`, or the generation error naming a type
## it refuses.
value : TypeTable, List(Named), U64 -> Try(Value, Str)
value = |table, names, type_id| {
	same = |swift| Ok({ swift, c: swift, read: |e| e, make: |e| e, release: Plain })
	match table.get(type_id) {
		RocU8 => same("UInt8")
		RocU16 => same("UInt16")
		RocU32 => same("UInt32")
		RocU64 => same("UInt64")
		RocI8 => same("Int8")
		RocI16 => same("Int16")
		RocI32 => same("Int32")
		RocI64 => same("Int64")
		RocBool => same("Bool")
		RocF64 => same("Double")
		RocDec => Ok({ swift: "Decimal", c: "RocDec", read: |e| "RocCore.readDec(${e})", make: |e| "RocCore.makeDec(${e})", release: Plain })
		RocStr => Ok({ swift: "String", c: "RocStr", read: |e| "RocCore.readStr(${e})", make: |e| "RocCore.makeStr(${e})", release: Refcounted(|e| "RocCore.releaseStr(${e})") })
		RocList(element) if is_byte(table, element) =>
		# A byte list copies its bytes in one go.
			Ok({
				swift: "[UInt8]",
				c: "RocList",
				read: |e| "${e}.bytes",
				make: |e| "RocList.ownedBytes(${e})",
				release: Refcounted(|e| "${e}.releaseBytes()"),
			})
		RocList(element) if noncopyable(table, element) => {
			# Elements that move are a `RocMoving`: read in order, and made by consuming each.
			el = value(table, names, element)?
			elements = elements_arg(el)
			Ok({
				swift: "RocMoving<${el.swift}>",
				c: "RocList",
				read: |e| "RocCore.readMoving(${e}, as: ${el.c}.self) { ${(el.read)("$0")} }",
				make: |e| "RocCore.makeMoving(${e}, as: ${el.c}.self, elements: ${elements}) { ${(el.make)("$0")} }",
				release: Refcounted(|e| "RocCore.releaseArray(${e}, as: ${el.c}.self, elements: ${elements})"),
			})
		}
		RocList(element) => {
			el = value(table, names, element)?
			elements = elements_arg(el)
			Ok({
				swift: "[${el.swift}]",
				c: "RocList",
				read: |e| "RocCore.readArray(${e}, as: ${el.c}.self) { ${(el.read)("$0")} }",
				make: |e| "RocCore.makeArray(${e}, as: ${el.c}.self, elements: ${elements}) { ${(el.make)("$0")} }",
				release: Refcounted(|e| "RocCore.releaseArray(${e}, as: ${el.c}.self, elements: ${elements})"),
			})
		}
		RocRecord(_) => declared_value(table, names, type_id)
		RocTagUnion(_) => {
			# Refuses `Dict`, `Set` and unions that hold nothing.
			_ = c_type(table, names, type_id)?
			declared_value(table, names, type_id)
		}
		RocBox(inner) => {
			shape = table.shape_id(inner)
			if boxes_union(table)(table.get(type_id)) and names.any(|n| n.shape == shape) {
				v = value(table, names, inner)?
				contents = elements_arg(v)
				Ok({
					swift: v.swift,
					c: "RocBox",
					read: |e| (v.read)("RocCore.readBox(${e}, as: ${v.c}.self)"),
					make: |e| "RocCore.makeBox(${(v.make)(e)}, contents: ${contents})",
					release: Refcounted(|e| "RocCore.releaseBox(${e}, as: ${v.c}.self, contents: ${contents})"),
				})
			} else {
				# An opaque box in a record field moves to Swift with the record: reading takes it,
				# making passes it back, and the record's release leaves it alone. A box of a named
				# record is a Swift type of its own (`typed_box_name`).
				swift = opaque_box_swift(table, table.get(type_id))
				Ok({
					swift,
					c: "RocBox",
					read: |e| "${swift}(taking: ${e})",
					make: |e| if (is_typed_box(table)(table.get(type_id))) "${e}.handedOff()" else "${e}.pointer",
					release: Plain,
				})
			}
		}
		_ => {
			c = c_type(table, names, type_id)?
			Err("SwiftGlue: ${c} has no Swift value type")
		}
	}
}

## The value of a type the glue declares (a record, tuple, tag union or
## `Try`): its Swift type's conversions, and its release when it holds
## references.
declared_value : TypeTable, List(Named), U64 -> Try(Value, Str)
declared_value = |table, names, type_id| {
	named = named_of(table, names, type_id)
	swift = swift_type(table, names, named)?
	release = if (table.layout(type_id).contains_refcounted) Refcounted(|e| "${swift}.release(${e})") else Plain
	Ok({ swift, c: c_name(named), read: |e| "${swift}(rocValue: ${e})", make: |e| "${e}.makeRoc()", release })
}

## The Swift type of a declared type: its name, or `Result<T, E>` for a
## `Try`.
swift_type : TypeTable, List(Named), Named -> Try(Str, Str)
swift_type = |table, names, named|
	match named.kind {
		Try(payloads) => {
			refuse_opaque_box(table, payloads.ok, "a Try")?
			refuse_opaque_box(table, payloads.err, "a Try")?
			ok = value(table, names, payloads.ok)?
			err = value(table, names, payloads.err)?
			Ok("Result<${ok.swift}, ${err.swift}>")
		}
		Record => Ok(named.name)
		Union => Ok(named.name)
		Fields => Err("SwiftGlue: ${named.origin} is only a tag's labels, with no Swift type of its own")
	}

## The Swift type of a `Try`'s error, which conforms to `Error`: it must be
## a type the glue declares (a record, tuple or tag union), or the
## generation fails naming the `Try`.
error_type : TypeTable, List(Named), Named, U64 -> Try(Str, Str)
error_type = |table, names, named, err| {
	declared = match table.get(err) {
		RocRecord(_) => Bool.True
		RocTagUnion(union) => try_payloads(union).is_err()
		_ => Bool.False
	}
	if declared {
		Ok(named_of(table, names, err).name)
	} else {
		Err("SwiftGlue: the error of ${named.origin} must be a record, tuple or tag union, to conform to Swift's `Error`")
	}
}

## A list's `RocElements` argument for elements of `el`.
elements_arg : Value -> Str
elements_arg = |el|
	match el.release {
		Plain => ".plain"
		Refcounted(release) => ".refcounted { ${release("$0.load(as: ${el.c}.self)")} }"
	}

## The Swift value type of a named record or tuple, nested in `extension
## <Parent>` when its name is dotted, and its conversions: `init(rocValue:)`,
## `makeRoc()` and `release(_:)`. A zero-sized field has no property (it has
## no C member either). Two fields with one Swift property fail the
## generation.
value_struct : TypeTable, List(Named), Named -> Try(Str, Str)
value_struct = |table, names, named| {
	c = c_name(named)
	fields = table.layout(named.type_id).record_fields().keep_if(|f| !f.is_padding and !f.is_zero_sized()).sort_with(|a, b| by_text(a.name, b.name))
	var $props = ""
	var $reads = []
	var $makes = ""
	var $releases = ""
	for field in fields {
		prop = field_property(field.name)
		match fields.find_first(|other| other.name != field.name and field_property(other.name) == prop) {
			Ok(other) => return Err("SwiftGlue: fields `${field.name}` and `${other.name}` of `${named.name}` are both `${prop}` in Swift")
			Err(_) => {}
		}
		if prop == "makeRoc" {
			return Err("SwiftGlue: field `${field.name}` of `${named.name}` is `makeRoc` in Swift, which the glue declares")
		}
		if fields.all(|f| is_tuple_field(f.name)) {
			refuse_opaque_box(table, field.type_id, "tuple `${named.name}`")?
		}
		v = value(table, names, field.type_id).map_err(|e| "${e} (in field `${field.name}` of `${named.name}`)")?
		member = "rocValue.${c_member(field.name)}"
		$props = Str.concat($props, "    let ${escaped(prop)}: ${v.swift}\n")
		$reads = $reads.append("${label(prop)}: ${(v.read)(member)}")
		$makes = Str.concat($makes, "        ${member} = ${(v.make)("self.${escaped(prop)}")}\n")
		match v.release {
			Plain => {}
			Refcounted(release) => {
				$releases = Str.concat($releases, "        ${release(member)}\n")
			}
		}
	}
	moves = noncopyable(table, named.type_id)
	# A record holding a typed box moves as the box does; making its Roc value consumes it.
	conformances = if (moves) "~Copyable, Sendable" else "Equatable, Hashable, Sendable"
	make_head = if (moves) "consuming func makeRoc()" else "func makeRoc()"
	props = $props
	nested = nested_decl(named.name, |last| "struct ${last}: ${conformances} {\n${props}}\n")
	reads = if ($reads.len() == 1) Str.join_with($reads, "") else Str.join_with($reads.map(|r| "\n            ${r}"), ",")
	Ok(
		\\
		\\${nested}
		\\extension ${named.name} {
		\\    /// A copy of `rocValue`. Reading never changes ownership.
		\\    init(rocValue: ${c}) {
		\\        self.init(${reads})
		\\    }
		\\
		\\    /// A new Roc value holding this one, uniquely owned by whoever
		\\    /// receives it (passing it to Roc moves it there).
		\\    ${make_head} -> ${c} {
		\\        var rocValue = ${c}()
		\\${$makes}        return rocValue
		\\    }
		\\
		\\    /// Release `rocValue`, a Roc value the caller owns (one a provided
		\\    /// procedure returned). Do not use it afterwards.
		\\    static func release(_ rocValue: ${c}) {
		\\${$releases}    }
		\\}
		\\
	)
}

## The declaration `decl(last)` of the type `name` whose last segment is
## `last`, in `extension <Parent>` when `name` is dotted.
nested_decl : Str, (Str -> Str) -> Str
nested_decl = |name, decl|
	match name.split_last(".") {
		Ok({ before, after }) => "extension ${before} {\n${indented(decl(after))}}\n"
		Err(_) => decl(name)
	}

## A tag union's C type. A union without payloads is an integer of the
## discriminant's size. Otherwise it is a struct of the payloads' C union,
## each tag's payload a member named after the tag (one payload is its own
## type at offset 0; several are a struct of `_0`, `_1`, … in the
## compiler's committed order), then the discriminant at
## `discriminant_offset64`; a union with one tag has no discriminant and is
## just its payload. Roc puts the discriminant straight after the largest
## payload, which can be inside the padding C gives the payload union (a
## 56-byte payload beside a `Dec`'s 16-byte alignment): then the payload
## union and a struct of the payload's bytes and the discriminant overlay
## each other, as anonymous members, so both keep their names. With assertions of the 64-bit size, alignment,
## discriminant offset and every payload field's offset.
union_struct : TypeTable, List(Named), Named -> Try(Str, Str)
union_struct = |table, names, named| {
	name = c_name(named)
	layout = table.layout(named.type_id)
	var $asserts = "_Static_assert(sizeof(${name}) == ${layout.size(Pointer64).to_str()}, \"${name} size\");\n_Static_assert(_Alignof(${name}) == ${layout.alignment(Pointer64).to_str()}, \"${name} alignment\");\n"
	if !layout.tag_union_has_payload() {
		discriminant = discriminant_c(named, layout.discriminant_size())?
		return Ok("typedef ${discriminant} ${name};\n${$asserts}\n")
	}
	var $members = ""
	for tag in layout.tag_layouts() {
		in_tag = |e| "${e} (in tag `${tag.name}` of `${named.name}`)"
		member = c_member(tag.name)
		match tag.payload {
			[] => {}
			[payload] =>
				if !table.is_zero_sized(payload) {
					c = c_type(table, names, payload).map_err(in_tag)?
					$members = Str.concat($members, "        ${c} ${member};\n")
				}
			_ => {
				var $fields = ""
				for field in tag.payload_fields {
					offset = AbiFieldLayout.offset(field, Pointer64)
					field_member = if (field.is_padding) field.name else c_member(field.name)
					line = if field.is_padding {
						"            uint8_t ${field.name}[${AbiFieldLayout.size(field, Pointer64).to_str()}];\n"
					} else if field.is_zero_sized() {
						""
					} else {
						c = c_type(table, names, field.type_id).map_err(in_tag)?
						"            ${c} ${field_member};\n"
					}
					$fields = Str.concat($fields, line)
					if offset != 0 and !line.is_empty() {
						$asserts = Str.concat($asserts, "_Static_assert(offsetof(${name}, payload.${member}.${field_member}) == ${offset.to_str()}, \"${name}.payload.${member}.${field_member} offset\");\n")
					}
				}
				$members = Str.concat($members, "        struct {\n${$fields}        } ${member};\n")
			}
		}
	}
	payload_union = "    union {\n${$members}    } payload;\n"
	body = if layout.discriminant_size() == 0 {
		payload_union
	} else {
		discriminant = discriminant_c(named, layout.discriminant_size())?
		offset = layout.discriminant_offset(Pointer64)
		$asserts = Str.concat($asserts, "_Static_assert(offsetof(${name}, discriminant) == ${offset.to_str()}, \"${name}.discriminant offset\");\n")
		if offset % layout.alignment(Pointer64) == 0 {
			"${payload_union}    ${discriminant} discriminant;\n"
		} else {
			# C pads a union to a multiple of its alignment, but Roc puts the discriminant
			# straight after the largest payload: overlay it on the payload union's padding.
			"    union {\n${indented(payload_union)}        struct {\n            uint8_t payload_bytes[${offset.to_str()}];\n            ${discriminant} discriminant;\n        };\n    };\n"
		}
	}
	Ok("typedef struct {\n${body}} ${name};\n${$asserts}\n")
}

## The C integer of a discriminant of `size` bytes.
discriminant_c : Named, U64 -> Try(Str, Str)
discriminant_c = |named, size|
	match size {
		1 => Ok("uint8_t")
		2 => Ok("uint16_t")
		4 => Ok("uint32_t")
		8 => Ok("uint64_t")
		_ => Err("SwiftGlue: ${named.origin} has a discriminant of ${size.to_str()} bytes, which C has no integer for")
	}

## One tag as the Swift enum's case: its name, its discriminant, its
## payloads' values with the C member each is read from (relative to the
## payload union), and whether it is `indirect` (a payload reaches a box of
## a recursive union).
## The offset is the payload's from the start of the union (the payload
## union sits at 0). A tag whose one payload is an anonymous record
## (`fields_payload`) has the record's fields as its payloads, each
## `Labelled` with its Swift property, in field-name order as a struct's
## properties are; any other payload is `Positional`.
Case : { name : Str, discriminant : U64, payloads : List(Payload), indirect : Bool }

Payload : { label : Label, value : Value, member : Str, type_id : U64, offset : U64 }

Label : [Positional, Labelled(Str)]

## A payload as Swift spells it in a case or its construction: `swift`
## (its type, or the expression building it) after its label, if any.
labelled : Payload, Str -> Str
labelled = |p, swift|
	match p.label {
		Positional => swift
		Labelled(name) => "${label(name)}: ${swift}"
	}

## The static members the glue declares on a tag union's Swift type, which no tag's case
## may be: its conversions and its memo input's.
glue_tag_members : List(Str)
glue_tag_members = ["makeRoc", "release", "rocAllocations", "rocRelease", "rocSameMemory", "sameMemory"]

## The cases of a tag union or `Try`, in tag-name order (the discriminants'
## order). A `Try`'s `Err` and `Ok` are `Result`'s `failure` and `success`;
## any other tag is camelCase (`TooBig` is `tooBig`), in backticks when
## Swift reserves it, and must not be a member the glue declares.
union_cases : TypeTable, List(Named), Named -> Try(List(Case), Str)
union_cases = |table, names, named| {
	var $cases = []
	for tag in table.layout(named.type_id).tag_layouts() {
		case_name = match named.kind {
			Try(_) => if (tag.name == "Ok") "success" else "failure"
			_ => {
				swift = lowered(tag.name)
				if glue_tag_members.contains(swift) {
					return Err("SwiftGlue: tag `${tag.name}` of `${named.name}` is `${swift}` in Swift, which the glue declares")
				}
				escaped(swift)
			}
		}
		in_tag = |e| "${e} (in tag `${tag.name}` of `${named.name}`)"
		member = c_member(tag.name)
		var $payloads = []
		var $index = 0.U64
		union = match table.get(named.type_id) {
			RocTagUnion(u) => u
			_ => {
				crash "glue invariant violated: ${named.name} has cases but is not a tag union"
			}
		}
		fields_of = match fields_payload(table, union, tag.payload) {
			Ok(record) => table.layout(record).record_fields().keep_if(|f| !f.is_padding and !f.is_zero_sized()).sort_with(|a, b| by_text(a.name, b.name))
			Err(Positional) => []
		}
		for field in fields_of {
			prop = field_property(field.name)
			match fields_of.find_first(|other| other.name != field.name and field_property(other.name) == prop) {
				Ok(other) => return Err("SwiftGlue: fields `${field.name}` and `${other.name}` of tag `${tag.name}` of `${named.name}` are both `${prop}` in Swift")
				Err(_) => {}
			}
			v = value(table, names, field.type_id).map_err(|e| in_tag("${e} (in field `${field.name}`)"))?
			$payloads = $payloads.append({ label: Labelled(prop), value: v, member: "${member}.${c_member(field.name)}", type_id: field.type_id, offset: AbiFieldLayout.offset(field, Pointer64) })
		}
		positional = if (fields_of.is_empty()) tag.payload.keep_if(|payload| !(tag.payload.len() == 1 and table.is_zero_sized(payload))) else []
		for payload in positional {
			refuse_opaque_box(table, payload, "tag `${tag.name}` of `${named.name}`")?
			v = value(table, names, payload).map_err(in_tag)?
			(at, offset) = if tag.payload.len() == 1 {
				(member, 0)
			} else {
				field_name = "_${$index.to_str()}"
				field_offset = match tag.payload_fields.find_first(|f| f.name == field_name) {
					Ok(field) => AbiFieldLayout.offset(field, Pointer64)
					Err(_) => {
						crash "glue invariant violated: tag ${tag.name} of ${named.name} has no payload field ${field_name}"
					}
				}
				("${member}.${c_member(field_name)}", field_offset)
			}
			$payloads = $payloads.append({ label: Positional, value: v, member: at, type_id: payload, offset })
			$index = $index + 1
		}
		indirect = tag.payload.any(|payload| reaches(table, payload, boxes_union(table)))
		$cases = $cases.append({ name: case_name, discriminant: tag.discriminant, payloads: $payloads, indirect })
	}
	Ok($cases)
}

## A tag union's Swift `enum` (cases with associated values, in tag-name
## order), or for a `Try` an extension of `Result<T, E>`, with the
## conversions `init(rocValue:)`, `makeRoc()` and `release(_:)` switching
## on the discriminant.
union_value : TypeTable, List(Named), Named -> Try(Str, Str)
union_value = |table, names, named| {
	c = c_name(named)
	layout = table.layout(named.type_id)
	cases = union_cases(table, names, named)?
	swift = swift_type(table, names, named)?
	head = match named.kind {
		Try(payloads) => {
			refuse_opaque_box(table, payloads.ok, "a Try")?
			refuse_opaque_box(table, payloads.err, "a Try")?
			ok = value(table, names, payloads.ok)?
			err = value(table, names, payloads.err)?
			"extension Result where Success == ${ok.swift}, Failure == ${err.swift}"
		}
		_ => "extension ${named.name}"
	}
	decl = match named.kind {
		Try(_) => ""
		_ => {
			case_lines = cases.map(
				|k| {
					indirect = if (k.indirect) "indirect " else ""
					payload = if (k.payloads.is_empty()) "" else "(${Str.join_with(k.payloads.map(|p| labelled(p, p.value.swift)), ", ")})"
					"    ${indirect}case ${k.name}${payload}\n"
				},
			)
			conformances = if (noncopyable(table, named.type_id)) "~Copyable, Sendable" else "Equatable, Hashable, Sendable"
			Str.concat("\n", nested_decl(named.name, |last| "enum ${last}: ${conformances} {\n${Str.join_with(case_lines, "")}}\n"))
		}
	}
	bindings = |k| {
		var $names = []
		for _ in k.payloads {
			$names = $names.append("let p${$names.len().to_str()}")
		}
		if ($names.is_empty()) "" else "(${Str.join_with($names, ", ")})"
	}
	unreachable = "        // The C type holds every discriminant value, but Roc writes only these.\n        default: fatalError(\"Roc: \\(rocValue${if (layout.tag_union_has_payload()) ".discriminant" else ""}) is not a discriminant of `${swift}`\")\n"
	(read_body, make_body, release_body) =
		if !layout.tag_union_has_payload() {
			reads = Str.join_with(cases.map(|k| "        case ${k.discriminant.to_str()}: self = .${k.name}\n"), "")
			makes = Str.join_with(cases.map(|k| "        case .${k.name}: ${k.discriminant.to_str()}\n"), "")
			(
				"        switch rocValue {\n${reads}${unreachable}        }\n",
				"        switch self {\n${makes}        }\n",
				"",
			)
		} else {
			construct = |k| if (k.payloads.is_empty()) ".${k.name}" else ".${k.name}(${Str.join_with(k.payloads.map(|p| labelled(p, (p.value.read)("rocValue.payload.${p.member}"))), ", ")})"
			stores = |k, indent| {
				var $index = 0.U64
				var $out = ""
				for p in k.payloads {
					$out = Str.concat($out, "${indent}rocValue.payload.${p.member} = ${(p.value.make)("p${$index.to_str()}")}\n")
					$index = $index + 1
				}
				$out
			}
			releases = |k, indent| Str.join_with(
				k.payloads.keep_oks(
					|p|
						match p.value.release {
							Refcounted(release) => Ok("${indent}${release("rocValue.payload.${p.member}")}\n")
							Plain => Err(Plain)
						},
				),
				"",
			)
			if layout.discriminant_size() == 0 {
				one = match cases {
					[k] => k
					_ => return Err("SwiftGlue: ${named.origin} has no discriminant but several tags")
				}
				(
					"        self = ${construct(one)}\n",
					"        switch self {\n        case .${one.name}${bindings(one)}:\n${stores(one, "            ")}        }\n",
					releases(one, "        "),
				)
			} else {
				reads = Str.join_with(cases.map(|k| "        case ${k.discriminant.to_str()}: self = ${construct(k)}\n"), "")
				makes = Str.join_with(cases.map(|k| "        case .${k.name}${bindings(k)}:\n${stores(k, "            ")}            rocValue.discriminant = ${k.discriminant.to_str()}\n"), "")
				release_cases = Str.join_with(
					cases.keep_oks(
						|k| {
							r = releases(k, "            ")
							if (r.is_empty()) Err(Plain) else Ok("        case ${k.discriminant.to_str()}:\n${r}")
						},
					),
					"",
				)
				# Every tag Roc writes is named, the ones holding nothing to release together, so an
				# unknown discriminant stops here as it does on the read.
				plain_cases = cases.keep_oks(|k| if (releases(k, "").is_empty()) Ok(k.discriminant.to_str()) else Err(Refcounted))
				holds_nothing = if (plain_cases.is_empty()) "" else "        case ${Str.join_with(plain_cases, ", ")}: break\n"
				(
					"        switch rocValue.discriminant {\n${reads}${unreachable}        }\n",
					"        switch self {\n${makes}        }\n",
					if (release_cases.is_empty()) "" else "        switch rocValue.discriminant {\n${release_cases}${holds_nothing}${unreachable}        }\n",
				)
			}
		}
	# A union holding a typed box moves as the box does; making its Roc value consumes it.
	(make_head, subject) = if (noncopyable(table, named.type_id)) ("consuming func makeRoc()", "consume self") else ("func makeRoc()", "self")
	make_fn = if !layout.tag_union_has_payload() {
		"    ${make_head} -> ${c} {\n${make_body.replace_each("switch self {", "switch ${subject} {")}    }\n"
	} else {
		"    ${make_head} -> ${c} {\n        var rocValue = ${c}()\n${make_body.replace_each("switch self {", "switch ${subject} {")}        return rocValue\n    }\n"
	}
	Ok(
		\\${decl}
		\\${head} {
		\\    /// A copy of `rocValue`. Reading never changes ownership.
		\\    init(rocValue: ${c}) {
		\\${read_body}    }
		\\
		\\    /// A new Roc value holding this one, uniquely owned by whoever
		\\    /// receives it (passing it to Roc moves it there).
		\\${make_fn}
		\\    /// Release `rocValue`, a Roc value the caller owns (one a provided
		\\    /// procedure returned). Do not use it afterwards.
		\\    static func release(_ rocValue: ${c}) {
		\\${release_body}    }
		\\}
		\\
	)
}

## How a memo input holds a value of a type, walking the generated layout as the C struct
## emitter does (every field but padding and zero-sized ones; a tag union's tag, then that
## tag's payloads): `same(a, b)`, a Swift expression of whether two C values are the same
## memory; `holds(value)`, the statements calling `visit` with the data of each allocation
## the value holds directly (a big string's, a list's, a box's); and `release(value)`, the
## statements dropping its one reference to each, a box's contents included.
MemoOf : { same : Str, Str -> Str, holds : Str -> List(Str), release : Str -> List(Str) }

## How a memo input holds `type_id` (`MemoOf`). Numbers and tags compare by value (`F64` by
## its bits); `Str`, `List` and `Box` by their words (a small `Str` by its text: its length
## byte and the bytes before it); a declared type by its conformance's functions. Only for a
## type `holdable` passes.
memo_of : TypeTable, List(Named), U64 -> Try(MemoOf, Str)
memo_of = |table, names, type_id| {
	nothing = |_| []
	by_value = Ok({ same: |a, b| "${a} == ${b}", holds: nothing, release: nothing })
	match table.get(type_id) {
		RocU8 | RocU16 | RocU32 | RocU64 | RocI8 | RocI16 | RocI32 | RocI64 | RocBool => by_value
		RocF64 => Ok({ same: |a, b| "${a}.bitPattern == ${b}.bitPattern", holds: nothing, release: nothing })
		RocDec => Ok({ same: |a, b| "${a}.lo == ${b}.lo && ${a}.hi == ${b}.hi", holds: nothing, release: nothing })
		RocStr =>
			Ok({
				same: |a, b| "RocCore.sameMemory(${a}, ${b})",
				holds: |e| ["if let at = RocCore.strAllocation(${e}) { visit(at) }"],
				release: |e| ["RocCore.releaseStr(${e})"],
			})
		RocList(element) => {
			c = held_swift_type(table, names, element)?
			elements = owned_elements(memo_of(table, names, element)?, c)
			Ok({
				same: |a, b| "RocCore.sameMemory(${a}, ${b})",
				holds: |e| ["if let at = RocCore.listAllocation(${e}) { visit(at) }"],
				release: |e| ["RocCore.releaseArray(${e}, as: ${c}.self, elements: ${elements})"],
			})
		}
		RocBox(inner) => {
			c = held_swift_type(table, names, inner)?
			contents = owned_elements(memo_of(table, names, inner)?, c)
			Ok({
				same: |a, b| "${a} == ${b}",
				holds: |e| ["visit(RocCore.boxData(${e}))"],
				release: |e| ["RocCore.releaseBox(${e}, as: ${c}.self, contents: ${contents})"],
			})
		}
		RocRecord(_) | RocTagUnion(_) => {
			named = named_of(table, names, type_id)
			match named.kind {
				Fields => Err("SwiftGlue: ${named.origin} is only a tag's labels, with no Swift type to hold it as a memo input")
				_ =>
					Ok({
						same: |a, b| "${named.name}.rocSameMemory(${a}, ${b}, RocMemoKey())",
						holds: |e| ["${named.name}.rocAllocations(${e}, RocMemoKey(), visit)"],
						release: |e| ["${named.name}.rocRelease(${e}, RocMemoKey())"],
					})
			}
		}
		_ => {
			c = c_type(table, names, type_id)?
			Err("SwiftGlue: ${c} is not a memo input")
		}
	}
}

## For a tag union some procedure's `…Owned` variant returns, where every tag carries
## nothing or one declared record, tuple or tag union a host can hold: its `Cases`, a
## noncopyable enum of its tags with each payload held on its own (`RocOwned<P>`), and
## `RocOwned.cases()`, which opens a held value into them. So a host holds a memo's input
## only inside the case that has one (`Showing(input)`), and cannot feed a slot from any
## other. Any other union gets nothing: a tag with more than one payload, labels, or a
## payload that is not a declared type (a `Str`, a `List`) has no one value to hold.
memo_cases : TypeTable, List(Named), Named -> Try(Str, Str)
memo_cases = |table, names, named| {
	layout = table.layout(named.type_id)
	if !layout.tag_union_has_payload() {
		return Ok("")
	}
	cases = union_cases(table, names, named)?
	var $decls = []
	var $arms = []
	for k in cases {
		match k.payloads {
			[] => {
				$decls = $decls.append("        case ${k.name}\n")
				$arms = $arms.append({ discriminant: k.discriminant, made: ".${k.name}" })
			}
			[p] => {
				holds_one =
					match (p.label, table.get(p.type_id)) {
						(Positional, RocRecord(_)) | (Positional, RocTagUnion(_)) =>
							holdable(table, names, p.type_id) and !table.is_zero_sized(p.type_id) and
								(
									match named_of(table, names, p.type_id).kind {
										Fields => Bool.False
										_ => Bool.True
									}
								)
						_ => Bool.False
					}
				if !holds_one {
					return Ok("")
				}
				input = named_of(table, names, p.type_id).name
				$decls = $decls.append("        case ${k.name}(RocOwned<${input}>)\n")
				$arms = $arms.append({ discriminant: k.discriminant, made: ".${k.name}(RocOwned<${input}>(retaining: rocValue.payload.${p.member}))" })
			}
			_ => return Ok("")
		}
	}
	body =
		if layout.discriminant_size() == 0 {
			match $arms {
				[one] => "        return ${one.made}\n"
				_ => return Err("SwiftGlue: ${named.origin} has no discriminant but several tags")
			}
		} else {
			arms = Str.join_with($arms.map(|a| "        case ${a.discriminant.to_str()}: return ${a.made}\n"), "")
			"        switch rocValue.discriminant {\n${arms}        // The C type holds every discriminant value, but Roc writes only these.\n        default: fatalError(\"Roc: \\(rocValue.discriminant) is not a discriminant of `${named.name}`\")\n        }\n"
		}
	Ok(
		"\nextension ${named.name} {\n    /// `${named.name}`'s tags as a held value opens into (`RocOwned.cases()`), each payload\n    /// held on its own.\n    enum Cases: ~Copyable {\n${Str.join_with($decls, "")}    }\n}\n\nextension RocOwned where Input == ${named.name} {\n    /// The held value's tag, its payload held on its own: one more reference to each\n    /// allocation the payload holds, and the union's own references dropped with `self`.\n    consuming func cases() -> ${named.name}.Cases {\n${body}    }\n}\n",
	)
}

## The Swift spelling of the C type of a list's element or a box's contents: a box is a
## `RocBox`, which C already makes optional.
held_swift_type : TypeTable, List(Named), U64 -> Try(Str, Str)
held_swift_type = |table, names, type_id|
	match table.get(type_id) {
		RocBox(_) => Ok("RocBox")
		_ => abi_swift_type(table, names, type_id)
	}

## A list's or box's `RocElements` argument for owned elements of `m`, whose C type is `c`.
owned_elements : MemoOf, Str -> Str
owned_elements = |m, c|
	match (m.release)("$0.load(as: ${c}.self)") {
		[] => ".plain"
		statements => ".refcounted { ${Str.join_with(statements, "; ")} }"
	}

## Whether a memo input can hold `type_id`: every record and tag union it reaches, inside
## boxes too, is one the glue declares, and every other type is one the value layer takes, so
## each box's contents have a C type to be released as. (A box of an opaque type,
## `Box(Held)`, has none: the glue never names what is behind a box.)
holdable : TypeTable, List(Named), U64 -> Bool
holdable = |table, names, type_id| holdable_in(table, names, [], type_id)

## `holdable`, through types not in `visiting` (a type met again inside itself adds nothing).
holdable_in : TypeTable, List(Named), List(U64), U64 -> Bool
holdable_in = |table, names, visiting, type_id|
	if visiting.contains(type_id) or table.is_zero_sized(type_id) {
		Bool.True
	} else {
		inner = visiting.append(type_id)
		declared = |shape| names.any(|n| n.shape == shape)
		match table.get(type_id) {
			RocRecord(_) => declared(table.shape_id(type_id)) and table.layout(type_id).record_fields().all(|field| field.is_padding or holdable_in(table, names, inner, field.type_id))
			RocTagUnion(_) => declared(table.shape_id(type_id)) and table.layout(type_id).tag_layouts().all(|tag| tag.payload.all(|payload| holdable_in(table, names, inner, payload)))
			RocList(element) => holdable_in(table, names, inner, element)
			RocBox(contents) => holdable_in(table, names, inner, contents)
			RocU8 | RocU16 | RocU32 | RocU64 | RocI8 | RocI16 | RocI32 | RocI64 | RocBool | RocF64 | RocDec | RocStr => Bool.True
			# What the value layer refuses, met only behind an opaque box (an opaque type's
			# internals, a function).
			_ => Bool.False
		}
	}

## A declared type's `RocMemoInput` conformance: the extension of its Swift type (a `Try`'s
## namespace), with `rocSameMemory`, `rocAllocations` and `rocRelease` over its C type.
memo_conformance : TypeTable, List(Named), Named -> Try(Str, Str)
memo_conformance = |table, names, named| {
	c = c_name(named)
	layout = table.layout(named.type_id)
	(same, holds, release) =
		match named.kind {
			Record => {
				var $sames = []
				var $holds = []
				var $releases = []
				for field in layout.record_fields() {
					if !field.is_padding and !field.is_zero_sized() {
						m = memo_of(table, names, field.type_id).map_err(|e| "${e} (in field `${field.name}` of `${named.name}`)")?
						member = c_member(field.name)
						$sames = $sames.append((m.same)("a.${member}", "b.${member}"))
						$holds = $holds.concat((m.holds)("value.${member}"))
						$releases = $releases.concat((m.release)("value.${member}"))
					}
				}
				("        ${Str.join_with($sames, "\n            && ")}\n", $holds.map(|s| "        ${s}\n"), $releases.map(|s| "        ${s}\n"))
			}
			Fields => return Err("SwiftGlue: ${named.origin} is only a tag's labels, with no Swift type to conform")
			_ =>
				if !layout.tag_union_has_payload() {
					("        a == b\n", [], [])
				} else {
					cases = union_cases(table, names, named)?
					var $tags = []
					for k in cases {
						var $sames = []
						var $holds = []
						var $releases = []
						for p in k.payloads {
							m = memo_of(table, names, p.type_id)?
							$sames = $sames.append((m.same)("a.payload.${p.member}", "b.payload.${p.member}"))
							$holds = $holds.concat((m.holds)("value.payload.${p.member}"))
							$releases = $releases.concat((m.release)("value.payload.${p.member}"))
						}
						$tags = $tags.append({ discriminant: k.discriminant, same: if ($sames.is_empty()) "true" else Str.join_with($sames, " && "), holds: $holds, releases: $releases })
					}
					if layout.discriminant_size() == 0 {
						match $tags {
							[one] => ("        ${one.same}\n", one.holds.map(|s| "        ${s}\n"), one.releases.map(|s| "        ${s}\n"))
							_ => return Err("SwiftGlue: ${named.origin} has no discriminant but several tags")
						}
					} else {
						same_cases = Str.join_with($tags.map(|t| "        case ${t.discriminant.to_str()}: return ${t.same}\n"), "")
						unreachable = "        // The C type holds every discriminant value, but Roc writes only these.\n        default: fatalError(\"Roc: \\(a.discriminant) is not a discriminant of `${named.name}`\")\n"
						# Every tag has its case, and the rest stops, as in the comparison. A union
						# none of whose tags holds an allocation has nothing to switch on.
						tags = $tags
						switched = |pick|
							if tags.all(|t| pick(t).is_empty()) {
								[]
							} else {
								lines = tags.map(
									|t|
										match pick(t) {
											[] => "        case ${t.discriminant.to_str()}: break\n"
											statements => "        case ${t.discriminant.to_str()}:\n${Str.join_with(statements.map(|s| "            ${s}\n"), "")}"
										},
								)
								["        switch value.discriminant {\n${Str.join_with(lines, "")}        // The C type holds every discriminant value, but Roc writes only these.\n        default: fatalError(\"Roc: \\(value.discriminant) is not a discriminant of `${named.name}`\")\n        }\n"]
							}
						(
							"        guard a.discriminant == b.discriminant else { return false }\n        switch a.discriminant {\n${same_cases}${unreachable}        }\n",
							switched(|t| t.holds),
							switched(|t| t.releases),
						)
					}
				}
		}
	Ok(
		\\
		\\extension ${named.name}: RocMemoInput {
		\\    typealias RocValue = ${c}
		\\
		\\    static func rocSameMemory(_ a: ${c}, _ b: ${c}, _: RocMemoKey) -> Bool {
		\\${same}    }
		\\
		\\    static func rocAllocations(_ value: ${c}, _: RocMemoKey, _ visit: (UnsafeMutableRawPointer) -> Void) {
		\\${Str.join_with(holds, "")}    }
		\\
		\\    static func rocRelease(_ value: ${c}, _: RocMemoKey) {
		\\${Str.join_with(release, "")}    }
		\\}
		\\
	)
}

## A type as a view reads it in place: its Swift type, and how to read it
## from a pointer expression inside the allocation an anchor expression
## names (`read(at, anchor)`).
ViewOf : { swift : Str, read : Str, Str -> Str }

## The view of `type_id`, or the generation error naming a type the value
## layer refuses (a view reads only what a value can hold). A scalar or
## `Dec` is read as its value; a string, list, record, tuple or tag union is
## a view (`RocStrView`, `RocListView<…>`, `<Name>View`); a recursive
## union's box is a view of the union it holds, holding the box.
view_of : TypeTable, List(Named), U64 -> Try(ViewOf, Str)
view_of = |table, names, type_id| {
	in_place = |swift| Ok({ swift, read: |at, anchor| "${swift}.rocView(at: ${at}, in: ${anchor})" })
	match table.get(type_id) {
		RocU8 => in_place("UInt8")
		RocU16 => in_place("UInt16")
		RocU32 => in_place("UInt32")
		RocU64 => in_place("UInt64")
		RocI8 => in_place("Int8")
		RocI16 => in_place("Int16")
		RocI32 => in_place("Int32")
		RocI64 => in_place("Int64")
		RocBool => in_place("Bool")
		RocF64 => in_place("Double")
		RocDec => in_place("Decimal")
		RocStr => in_place("RocStrView")
		RocList(element) => {
			el = view_of(table, names, element)?
			in_place("RocListView<${el.swift}>")
		}
		RocRecord(_) | RocTagUnion(_) => {
			# Refuses what the value layer refuses (`Dict`, `Set`, unions that hold nothing).
			_ = value(table, names, type_id)?
			in_place(view_name(named_of(table, names, type_id)))
		}
		RocBox(_) if !boxes_union(table)(table.get(type_id)) => Err("SwiftGlue: an opaque box has no view")
		RocBox(inner) => {
			# Refuses every box but a recursive union's own occurrence.
			_ = value(table, names, type_id)?
			swift = view_name(named_of(table, names, inner))
			Ok({ swift, read: |at, _| "${swift}.rocView(boxed: ${at}.load(as: RocBox.self))" })
		}
		_ =>
			match value(table, names, type_id) {
				Ok(v) => Err("SwiftGlue: ${v.swift} has no view")
				Err(e) => Err(e)
			}
	}
}

## The view class of a declared type, nested in it: `Order.Line` is
## `Order.Line.View`, and a `Try` named `AttemptResult` (a namespace, as
## the `Try` is Swift's `Result`) is `AttemptResult.View`.
view_name : Named -> Str
view_name = |named| "${named.name}.View"

## The members a view class declares, which no field may be in Swift.
view_members : List(Str)
view_members = ["rocAnchor", "rocAt", "rocElements", "rocView", "releaseBox"]

## The pointer expression `offset` bytes into the value a view reads.
view_at : U64 -> Str
view_at = |offset| if (offset == 0) "rocAt" else "(rocAt + ${offset.to_str()})"

## A declared type's view class, nested like its Swift type: the value at a
## pointer inside an anchor's allocation, holding one reference to it, with
## `members` (its fields, or its `value`).
view_class : Named, Value, Str -> Str
view_class = |named, v, members|
	nested_decl(
		view_name(named),
		|last|
			\\/// A view of `${v.swift}` in place, holding one reference to the
			\\/// allocation it sits in (see the view layer's notes).
			\\final class ${last}: RocViewElement, @unchecked Sendable {
			\\    // Unchecked: it reads Roc's heap through a raw pointer, kept alive by
			\\    // its one reference; Roc's refcounts are atomic and nothing writes a
			\\    // value a view reads.
			\\    typealias RocValue = ${v.c}
			\\    private let rocAt: UnsafeRawPointer
			\\    private let rocAnchor: RocAnchor
			\\
			\\    /// A view of the value at `at` inside `anchor`'s allocation, taking
			\\    /// its own reference to it.
			\\    init(at: UnsafeRawPointer, in anchor: RocAnchor) {
			\\        anchor.retain()
			\\        rocAt = at
			\\        rocAnchor = anchor
			\\    }
			\\
			\\    deinit { rocAnchor.release() }
			\\
			\\    static var rocElements: RocElements { ${elements_arg(v)} }
			\\
			\\    static func rocView(at: UnsafeRawPointer, in anchor: RocAnchor) -> ${last} { ${last}(at: at, in: anchor) }
			\\${members}}
			\\
	)

## A record or tuple's view class: one computed property per field, in
## field-name order as in the value type, each read in place at the
## field's offset (the header asserts each one).
record_view : TypeTable, List(Named), Named -> Try(Str, Str)
record_view = |table, names, named| {
	v = declared_value(table, names, named.type_id)?
	fields = table.layout(named.type_id).record_fields().keep_if(|f| !f.is_padding and !f.is_zero_sized()).sort_with(|a, b| by_text(a.name, b.name))
	var $props = ""
	for field in fields {
		prop = field_property(field.name)
		if view_members.contains(prop) {
			return Err("SwiftGlue: field `${field.name}` of `${named.name}` is `${prop}` in Swift, which the glue's views declare")
		}
		fv = view_of(table, names, field.type_id).map_err(|e| "${e} (in field `${field.name}` of `${named.name}`)")?
		$props = Str.concat($props, "\n    var ${escaped(prop)}: ${fv.swift} { ${(fv.read)(view_at(AbiFieldLayout.offset(field, Pointer64)), "rocAnchor")} }\n")
	}
	Ok(Str.concat("\n", view_class(named, v, $props)))
}

## A tag union's (or `Try`'s) view class, whose `value` reads the tag now
## into `<Name>.Viewed`: its cases with the payloads as views. A `Try` is
## Swift's `Result`, which cannot hold views as its error, so its `Viewed`
## (`success`, `failure`) nests in the view class.
union_view : TypeTable, List(Named), Named -> Try(Str, Str)
union_view = |table, names, named| {
	v = declared_value(table, names, named.type_id)?
	layout = table.layout(named.type_id)
	cases = union_cases(table, names, named)?
	var $case_lines = ""
	var $reads = []
	for k in cases {
		var $swifts = []
		var $values = []
		for p in k.payloads {
			pv = view_of(table, names, p.type_id)?
			$swifts = $swifts.append(labelled(p, pv.swift))
			$values = $values.append(labelled(p, (pv.read)(view_at(p.offset), "rocAnchor")))
		}
		payload = if ($swifts.is_empty()) "" else "(${Str.join_with($swifts, ", ")})"
		$case_lines = Str.concat($case_lines, "    case ${k.name}${payload}\n")
		construct = if ($values.is_empty()) ".${k.name}" else ".${k.name}(${Str.join_with($values, ", ")})"
		$reads = $reads.append({ discriminant: k.discriminant, construct })
	}
	viewed_doc = "/// A `${v.swift}` as its view reads it: the payloads that are\n/// strings, lists, records or tag unions are views.\n"
	viewed_decl = "${viewed_doc}enum Viewed: Sendable {\n${$case_lines}}\n"
	(viewed_outside, viewed_inside, viewed_type) = match named.kind {
		Try(_) => ("", Str.concat("\n", indented(viewed_decl)), "Viewed")
		_ => ("\nextension ${named.name} {\n${indented(viewed_decl)}}\n", "", "${named.name}.Viewed")
	}
	unreachable = |d| "        // The C type holds every discriminant value, but Roc writes only these.\n        default: fatalError(\"Roc: \\(${d}) is not a discriminant of `${v.swift}`\")\n"
	reads = $reads
	switched = |d| {
		lines = Str.join_with(reads.map(|r| "        case ${r.discriminant.to_str()}: return ${r.construct}\n"), "")
		"        let discriminant = ${d}\n        switch discriminant {\n${lines}${unreachable("discriminant")}        }\n"
	}
	body =
		if !layout.tag_union_has_payload() {
			switched("rocAt.load(as: ${discriminant_swift(named, layout.discriminant_size())?}.self)")
		} else if layout.discriminant_size() == 0 {
			match $reads {
				[one] => "        return ${one.construct}\n"
				_ => return Err("SwiftGlue: ${named.origin} has no discriminant but several tags")
			}
		} else {
			switched("${view_at(layout.discriminant_offset(Pointer64))}.load(as: ${discriminant_swift(named, layout.discriminant_size())?}.self)")
		}
	members = "${viewed_inside}\n    /// The tag and its payloads, read now (each view takes its own reference).\n    var value: ${viewed_type} {\n${body}    }\n"
	Ok(Str.concat(viewed_outside, Str.concat("\n", view_class(named, v, members))))
}

## The Swift integer of a discriminant of `size` bytes.
discriminant_swift : Named, U64 -> Try(Str, Str)
discriminant_swift = |named, size|
	match size {
		1 => Ok("UInt8")
		2 => Ok("UInt16")
		4 => Ok("UInt32")
		8 => Ok("UInt64")
		_ => Err("SwiftGlue: ${named.origin} has a discriminant of ${size.to_str()} bytes, which Swift has no integer for")
	}

## The first type a view the glue declares would share a name with, as the
## error naming both: a declared type's `<Name>.View`, or a union's
## `<Name>.Viewed`.
view_collision : List(Named) -> Try({}, Str)
view_collision = |names| {
	for named in names {
		declared = match named.kind {
			Union => [view_name(named), "${named.name}.Viewed"]
			Fields => []
			_ => [view_name(named)]
		}
		for view in declared {
			match names.find_first(|other| other.name == view) {
				Ok(other) => return Err("SwiftGlue: `${view}`, a view the glue declares for ${named.origin}, is also ${other.origin}")
				Err(_) => {}
			}
		}
	}
	Ok({})
}

## Every proper prefix of a dotted name that no named type or typed box
## declares, and every `Try`'s name (its view nests there, as the `Try`
## itself is Swift's `Result`), each once, shortest first: Swift needs a
## namespace for it.
namespaces : List(Named), List(TypedBox) -> List(Str)
namespaces = |names, boxes| {
	declared = names.keep_if(
		|n|
			match n.kind {
				Record | Union => Bool.True
				Try(_) | Fields => Bool.False
			},
	).map(|n| n.name).concat(boxes.map(|b| b.name))
	owned = names.map(
		|n| {
			segments = n.name.split_on(".")
			match n.kind {
				Try(_) => segments
				_ => segments.drop_last(1)
			}
		},
	).concat(boxes.map(|b| b.name.split_on(".").drop_last(1)))
	var $out = []
	for owners in owned {
		var $prefix = ""
		for segment in owners {
			$prefix = if ($prefix == "") segment else "${$prefix}.${segment}"
			if !declared.contains($prefix) and !$out.contains($prefix) {
				$out = $out.append($prefix)
			}
		}
	}
	$out
}

## A namespace enum, nested like a named type.
namespace_decl : Str -> Str
namespace_decl = |name|
	match name.split_last(".") {
		Ok({ before, after }) => "\nextension ${before} {\n    /// A namespace for the types nested in `${name}`.\n    enum ${after} {}\n}\n"
		Err(_) => "\n/// A namespace for the types nested in `${name}`.\nenum ${name} {}\n"
	}

## `text` with every non-empty line indented four spaces.
indented : Str -> Str
indented = |text| Str.join_with(text.split_on("\n").map(|line| if (line == "") line else "    ${line}"), "\n")

## How `a` sorts against `b`, byte by byte.
by_text : Str, Str -> [Before, Same, After]
by_text = |a, b| {
	theirs = b.to_utf8()
	var $index = 0.U64
	for byte in a.to_utf8() {
		match theirs.get($index) {
			Ok(other) => {
				if byte < other {
					return Before
				}
				if byte > other {
					return After
				}
			}
			Err(_) => return After
		}
		$index = $index + 1
	}
	if (theirs.len() > $index) Before else Same
}

## How a provided procedure's wrapper passes an argument or result: a box
## or a list of boxes passes as it is (`Raw`, with its Swift spelling), so
## Swift owns it as today, except a box of a named record, which passes as
## its own Swift type (`Typed`, `typed_box_name`), whose pointer the wrapper
## reads; everything else, byte lists included, is a plain Swift value the
## wrapper converts.
Passed : [Raw(Str), Typed(Str), Converted(Value)]

## Whether `type_id` is `U8`, so a list of it is a byte list.
is_byte : TypeTable, U64 -> Bool
is_byte = |table, type_id|
	match table.get(type_id) {
		RocU8 => Bool.True
		_ => Bool.False
	}

passed : TypeTable, List(Named), U64 -> Try(Passed, Str)
passed = |table, names, type_id|
	match table.get(type_id) {
		RocBox(_) =>
			match typed_box_name(table, table.get(type_id)) {
				Ok(name) => Ok(Typed(name))
				Err(Untyped) => Ok(Raw("RocBox?"))
			}
		RocList(element) =>
			match table.get(element) {
				RocBox(_) => abi_swift_type(table, names, type_id).map_ok(|t| Raw(t))
				_ => value(table, names, type_id).map_ok(|v| Converted(v))
			}
		_ => value(table, names, type_id).map_ok(|v| Converted(v))
	}

## Whether a provided procedure returning `ret` gets a `…View` variant: its
## result is a converted value (not `{}`, a byte list or a box).
has_view : TypeTable, List(Named), U64 -> Bool
has_view = |table, names, ret|
	match table.get(ret) {
		RocUnit => Bool.False
		RocList(element) if is_byte(table, element) => Bool.False
		_ if reaches_opaque_box(table, ret) => Bool.False
		_ =>
			match passed(table, names, ret) {
				Ok(Converted(_)) => Bool.True
				_ => Bool.False
			}
	}

## The Swift type a provided procedure returning `ret` holds its result as, in its
## `…Owned` variant: a declared record, tuple, tag union or `Try` (its namespace) that is a
## memo input (`holdable`).
owned_input : TypeTable, List(Named), U64 -> Try(Str, [NotHeld])
owned_input = |table, names, ret|
	match table.get(ret) {
		RocRecord(_) | RocTagUnion(_) if !table.is_zero_sized(ret) and holdable(table, names, ret) =>
			match named_of(table, names, ret).kind {
				Fields => Err(NotHeld)
				_ => Ok(named_of(table, names, ret).name)
			}
		_ => Err(NotHeld)
	}

## One provided procedure as a Swift function: it makes a Roc value of each
## converted argument (which moves into Roc), calls, copies the result out
## and releases it. Boxes pass as they are. A converted
## result also gets a `…View` variant returning its view (`viewed`).
procedure : TypeTable, List(Named), Str, Str, List(U64), U64 -> Try({ swift : Str, viewed : Bool }, Str)
procedure = |table, names, name, symbol, args, ret| {
	swift_name = camel(swift_base(name, symbol))
	var $params = []
	var $call = []
	var $guarded_params = ["_ jump: UnsafeMutablePointer<jmp_buf>"]
	var $guarded_call = []
	var $raw = Bool.False
	var $converted = Bool.False
	var $lend_params = []
	var $lend_args = []
	var $lends = Bool.False
	var $lent_shapes = []
	var $index = 0.U64
	for arg in args {
		param = "arg${$index.to_str()}"
		match passed(table, names, arg)? {
			Raw(swift) => {
				$params = $params.append("_ ${param}: ${swift}")
				$call = $call.append(param)
				$raw = Bool.True
				match table.get(arg) {
					RocBox(contents) => {
						$lent_shapes = $lent_shapes.append(table.shape_id(contents))
						$lend_params = $lend_params.append("lending ${param}: borrowing RocOpaqueBox")
						$lend_args = $lend_args.append("${param}.lent()")
						$lends = Bool.True
					}
					_ => {
						$lend_params = $lend_params.append("_ ${param}: ${swift}")
						$lend_args = $lend_args.append(param)
					}
				}
			}
			Typed(swift) => {
				# A typed box is noncopyable: the wrapper consumes it, so it is passed back once.
				$params = $params.append("_ ${param}: consuming ${swift}")
				$call = $call.append("${param}.handedOff()")
				$raw = Bool.True
				match table.get(arg) {
					RocBox(contents) => {
						$lent_shapes = $lent_shapes.append(table.shape_id(contents))
					}
					_ => {}
				}
				$lend_params = $lend_params.append("lending ${param}: borrowing ${swift}")
				$lend_args = $lend_args.append("${swift}(taking: ${param}.lent())")
				$lends = Bool.True
			}
			Converted(v) => {
				owned = if (noncopyable(table, arg)) "consuming " else ""
				$params = $params.append("_ ${param}: ${owned}${v.swift}")
				$call = $call.append((v.make)(param))
				$converted = Bool.True
				$lend_params = $lend_params.append("_ ${param}: ${owned}${v.swift}")
				$lend_args = $lend_args.append(param)
			}
		}
		$guarded_params = $guarded_params.append("_ ${param}: ${abi_swift_type(table, names, arg)?}")
		$guarded_call = $guarded_call.append(param)
		$index = $index + 1
	}
	call = "${symbol}(${Str.join_with($call, ", ")})"
	(ret_swift, body) = match table.get(ret) {
		RocUnit => ("Void", "        ${call}\n")
		_ =>
			match passed(table, names, ret)? {
				Raw(swift) => {
					$raw = Bool.True
					(swift, "        ${call}\n")
				}
				Typed(swift) => {
					$raw = Bool.True
					(swift, "        ${swift}(taking: ${call})\n")
				}
				Converted(v) => {
					$converted = Bool.True
					match v.release {
						Plain => (v.swift, "        ${(v.read)(call)}\n")
						Refcounted(release) => (v.swift, "        let result = ${call}\n        let value = ${(v.read)("result")}\n        ${release("result")}\n        return value\n")
					}
				}
			}
	}
	ownership =
		if $converted {
			raw_note = if ($raw) "\n    /// A box passed as it is moves into Roc: do not use or release it\n    /// after the call. One returned as it is is owned by the caller; an\n    /// opaque box can only be released by passing it back to Roc." else ""
			"    /// `${name}` (`${symbol}`). The arguments are copied into new Roc\n    /// values that move into Roc, and the result is copied out and\n    /// released here.${raw_note}\n"
		} else {
			"    /// `${name}` (`${symbol}`). Every refcounted argument (list or box)\n    /// moves into Roc: do not use or release it after the call. The\n    /// result is owned by the caller; an opaque box in it can only be\n    /// released by passing it back to Roc.\n"
		}
	guarded_call = Str.join_with($guarded_call.map(|c| ", ${c}"), "")
	guarded_params = Str.join_with($guarded_params, ", ")
	guarded = match table.get(ret) {
		RocUnit =>
			\\    static func ${swift_name}Guarded(${guarded_params}) -> Bool {
			\\        roc_guarded_${symbol}(jump${guarded_call})
			\\    }
		_ => {
			abi_ret = abi_swift_type(table, names, ret)?
			zero = match table.get(ret) {
				RocBox(_) => "nil"
				_ => "${abi_ret}()"
			}
			\\    static func ${swift_name}Guarded(${guarded_params}) -> ${abi_ret}? {
			\\        var out: ${abi_ret} = ${zero}
			\\        return roc_guarded_${symbol}(jump, &out${guarded_call}) ? out : nil
			\\    }
		}
	}
	view =
		if has_view(table, names, ret) {
			vw = view_of(table, names, ret)?
			raw_note = if ($raw) "\n    /// A box passed as it is moves into Roc: do not use or release it\n    /// after the call." else ""
			"    /// `${name}` with its result read in place: a view holding Roc's\n    /// result (see the view layer's notes) instead of a copy. The\n    /// arguments are copied into new Roc values that move into Roc.${raw_note}\n    static func ${swift_name}View(${Str.join_with($params, ", ")}) -> ${vw.swift} {\n        ${vw.swift}.rocView(owning: ${call})\n    }\n\n"
		} else {
			""
		}
	owned = match owned_input(table, names, ret) {
		Ok(input) => {
			raw_note = if ($raw) "\n    /// A box passed as it is moves into Roc: do not use or release it\n    /// after the call." else ""
			"    /// `${name}` with its result held, not copied: a `RocOwned` takes Roc's\n    /// result, to compare by memory (`${input}.sameMemory`). The arguments are\n    /// copied into new Roc values that move into Roc.${raw_note}\n    static func ${swift_name}Owned(${Str.join_with($params, ", ")}) -> RocOwned<${input}> {\n        RocOwned(taking: ${call})\n    }\n\n"
		}
		Err(NotHeld) => ""
	}
	# A box the procedure only reads can be lent rather than given: the holder keeps it. A
	# procedure that returns `{}`, or a result holding a box of what it was passed a box of,
	# takes the box (drops it, or hands back the next one), so it has no lending variant: lent,
	# the caller's box would leak, and Roc could not update it in place.
	lent_shapes = $lent_shapes
	hands_back = |repr|
		match repr {
			RocBox(contents) => lent_shapes.contains(table.shape_id(contents))
			_ => Bool.False
		}
	reads = match table.get(ret) {
		RocUnit => Bool.False
		_ => !reaches(table, ret, hands_back)
	}
	lending =
		if $lends and reads {
			lend_params = Str.join_with($lend_params, ", ")
			lend_args = Str.join_with($lend_args, ", ")
			lend_doc = "    /// `${swift_name}` with each box lent, not given: the call takes a reference\n    /// of its own (the box's `lent()`), and the holder keeps its box. Only a\n    /// procedure that reads the box has one (its result is not `{}` and holds no\n    /// box of the same type).\n"
			lent_wrapper = "${lend_doc}    static func ${swift_name}(${lend_params}) -> ${ret_swift} {\n        ${swift_name}(${lend_args})\n    }\n\n"
			lent_owned = match owned_input(table, names, ret) {
				Ok(input) => "${lend_doc}    static func ${swift_name}Owned(${lend_params}) -> RocOwned<${input}> {\n        ${swift_name}Owned(${lend_args})\n    }\n\n"
				Err(NotHeld) => ""
			}
			Str.concat(lent_wrapper, lent_owned)
		} else {
			""
		}
	guarded_doc = if ($converted) "    /// `${name}` under the jump point `jump` (`roc_guarded_${symbol}`),\n    /// with Roc's own values: `roc_guard_unwind(jump)` from inside the call\n    /// comes back here with no result (nil, or false), abandoning\n    /// everything the call held. Every refcounted argument moves into Roc\n    /// either way; the result is owned by the caller.\n" else "    /// `${name}` under the jump point `jump` (`roc_guarded_${symbol}`):\n    /// as `${swift_name}`, except that `roc_guard_unwind(jump)` from\n    /// inside the call comes back here with no result (nil, or false),\n    /// abandoning everything the call held. The arguments move into\n    /// Roc either way.\n"
	Ok({ swift: "${ownership}    static func ${swift_name}(${Str.join_with($params, ", ")}) -> ${ret_swift} {\n${body}    }\n\n${view}${owned}${lending}${guarded_doc}${guarded}\n\n", viewed: !view.is_empty() })
}

## A provided procedure under a jump point: the header's `roc_guarded_*`.
## The jump point is taken in this C frame, which then calls Roc directly,
## so unwinding to it skips only Roc frames and the frame of the runtime
## symbol or hosted function that unwinds. It is never inlined: a frame
## that called `_setjmp` must not become part of its (Swift) caller.
guarded_decl : TypeTable, List(Named), Str, List(U64), U64 -> Try(Str, Str)
guarded_decl = |table, names, symbol, args, ret| {
	var $params = []
	var $call = []
	var $index = 0.U64
	for arg in args {
		$params = $params.append(", ${c_type(table, names, arg)?} arg${$index.to_str()}")
		$call = $call.append("arg${$index.to_str()}")
		$index = $index + 1
	}
	call = "${symbol}(${Str.join_with($call, ", ")})"
	params = Str.join_with($params, "")
	match table.get(ret) {
		RocUnit => Ok("static __attribute__((noinline)) bool roc_guarded_${symbol}(jmp_buf *_Nonnull jump${params}) {\n    if (_setjmp(*jump) != 0) return false;\n    ${call};\n    return true;\n}\n\n")
		_ => {
			ret_c = c_type(table, names, ret)?
			Ok("static __attribute__((noinline)) bool roc_guarded_${symbol}(jmp_buf *_Nonnull jump, ${ret_c} *_Nonnull out${params}) {\n    if (_setjmp(*jump) != 0) return false;\n    *out = ${call};\n    return true;\n}\n\n")
		}
	}
}

guard_prelude : Str
guard_prelude =
	\\
	\\// Guarded calls. `roc_guarded_<symbol>` takes a jump point and calls the
	\\// provided symbol; `roc_guard_unwind`, called on the same thread from a
	\\// runtime symbol or a hosted function while that call runs, returns to
	\\// it, abandoning the Roc frames between. Only a host that then discards
	\\// everything the abandoned call held (its whole heap) may unwind.
	\\static inline _Noreturn void roc_guard_unwind(jmp_buf *_Nonnull jump) { _longjmp(*jump, 1); }
	\\
	\\

## One hosted function: its C declaration, its typed requirement in
## `RocHostedFunctions` and the `@_cdecl` export that forwards to it.
HostedGlue : { decl : Str, requirement : Str, export : Str }

## How a hosted function's export passes its result: nothing (`{}`), a box
## of an integer (a host handle) as it is, or a plain Swift value the export
## makes a new Roc value of. Each moves to Roc. (Every argument is a plain
## Swift value the export copies Roc's value into, releasing Roc's: Roc
## hands every refcounted argument over, but for boxes: `GivenBack`.) `GivenBack` is a record,
## as its C type, that hands back every box the function took: the host may look at a box's memory
## while it has it, and never has one to free.
HostedResult : [Nothing, Handle, Converted(Value), GivenBack(Str)]

## The C declaration, Swift requirement and export of a hosted function, or
## the generation error naming it. Only the arguments the C ABI passes are
## parameters (`ArgShape`: a zero-sized argument is not passed).
hosted_glue : TypeTable, List(Named), HostedFunctionInfo -> Try(HostedGlue, Str)
hosted_glue = |table, names, func| {
	name = func.name
	symbol = func.ffi_symbol
	lent = gives_boxes_back(table, func)
	var $c = []
	var $abi = []
	var $swift = []
	var $reads = ""
	var $call = []
	var $index = 0.U64
	for arg in ArgShape.from_table(table).abi_visible_type_ids(func.arg_type_ids) {
		param = "arg${$index.to_str()}"
		$c = $c.append("${c_type(table, names, arg).map_err(|e| in_entry(name, e))?} ${param}")
		v = if (lent and is_box(table, arg)) lent_box else hosted_arg(table, names, name, arg)?
		$abi = $abi.append("_ ${param}: ${v.c}")
		$swift = $swift.append("_ ${param}: ${v.swift}")
		if v.c == v.swift {
			$call = $call.append(param)
		} else {
			value_name = "value${$index.to_str()}"
			$reads = Str.concat($reads, "    let ${value_name} = ${(v.read)(param)}\n")
			released = match v.release {
				Plain => ""
				Refcounted(release) => "    ${release(param)}\n"
			}
			$reads = Str.concat($reads, released)
			$call = $call.append(value_name)
		}
		$index = $index + 1
	}
	result = match table.get(func.ret_type_id) {
		RocUnit => Nothing
		RocBox(_) =>
			match handle_box(table, name, func.ret_type_id) {
				Ok(_) => Handle
				Err(e) => return Err(e)
			}
		_ if lent => GivenBack(c_type(table, names, func.ret_type_id).map_err(|e| in_entry(name, e))?)
		_ => Converted(hosted_arg(table, names, name, func.ret_type_id)?)
	}
	method = hosted_method(name)
	call = "RocHosted.${method}(${Str.join_with($call, ", ")})"
	(ret_c, ret_abi, ret_swift, ret_body) = match result {
		Nothing => ("void", "", "Void", "    ${call}\n")
		Handle => ("void *_Nonnull", " -> UnsafeMutableRawPointer", "UnsafeMutableRawPointer", "    return ${call}\n")
		Converted(v) => (c_type(table, names, func.ret_type_id).map_err(|e| in_entry(name, e))?, " -> ${v.c}", v.swift, "    return ${(v.make)(call)}\n")
		GivenBack(c) => (c, " -> ${c}", c, "    return ${call}\n")
	}
	c_params = if ($c.is_empty()) "void" else Str.join_with($c, ", ")
	requirement =
		\\    /// `${name} : ${func.type_str}` (`${symbol}`). The arguments are
		\\    /// copies of Roc's; the result is made into a new Roc value that
		\\    /// moves to Roc (a box returned as it is moves to Roc too, and every
		\\    /// box taken must be returned).
		\\    static func ${method}(${Str.join_with($swift, ", ")}) -> ${ret_swift}
		\\
		\\
	export =
		\\/// `${symbol}`: Roc hands over every refcounted argument, so each one
		\\/// is copied into a Swift value and released here${if (lent) " (a box is passed as it is,\n/// and goes back to Roc in the result)" else ""}.
		\\@_cdecl("${symbol}")
		\\public func ${symbol}_export(${Str.join_with($abi, ", ")})${ret_abi} {
		\\${$reads}${ret_body}}
		\\
		\\
	Ok({ decl: "${ret_c} ${symbol}(${c_params}); // ${name} : ${func.type_str}\n", requirement, export })
}

## Whether a hosted function takes boxes and its result, a record, has a field for each of them: a
## box it took and kept, the host could not free.
gives_boxes_back : TypeTable, HostedFunctionInfo -> Bool
gives_boxes_back = |table, func| {
	taken = func.arg_type_ids.keep_if(|arg| is_box(table, arg)).len()
	match table.get(func.ret_type_id) {
		RocRecord(_) => taken > 0 and table.layout(func.ret_type_id).record_fields().keep_if(|field| !field.is_padding and is_box(table, field.type_id)).len() == taken
		_ => Bool.False
	}
}

is_box : TypeTable, U64 -> Bool
is_box = |table, type_id|
	match table.get(type_id) {
		RocBox(_) => Bool.True
		_ => Bool.False
	}

## A box a hosted function looks at and gives back, passed as it is.
lent_box : Value
lent_box = { c: "RocBox", swift: "RocBox", read: |e| e, make: |e| e, release: Plain }

## A hosted function's argument (or result) as the plain Swift value its
## export passes, or the generation error naming the function.
hosted_arg : TypeTable, List(Named), Str, U64 -> Try(Value, Str)
hosted_arg = |table, names, name, type_id|
	match table.get(type_id) {
		RocBox(_) => Err("SwiftGlue: hosted function ${name} takes a box and does not give it back in a record")
		_ if reaches_opaque_box(table, type_id) and !is_box_list(table, type_id) => Err("SwiftGlue: hosted function ${name} uses a value that holds an opaque box")
		RocList(element) =>
			match table.get(element) {
				RocBox(_) => Err("SwiftGlue: hosted function ${name} uses a list of boxes")
				_ => value(table, names, type_id).map_err(|e| in_entry(name, e))
			}
		_ => value(table, names, type_id).map_err(|e| in_entry(name, e))
	}

## Whether `type_id` is a list of boxes (hosted functions refuse those by their own message).
is_box_list : TypeTable, U64 -> Bool
is_box_list = |table, type_id|
	match table.get(type_id) {
		RocList(element) =>
			match table.get(element) {
				RocBox(_) => Bool.True
				_ => Bool.False
			}
		_ => Bool.False
	}

hosted_prelude : Str
hosted_prelude =
	\\
	\\/// The platform's hosted functions, each a static requirement the host
	\\/// meets in its `RocHosted` type; the exports below are the symbols
	\\/// compiled Roc calls, and each forwards to it.
	\\protocol RocHostedFunctions {
	\\

## `Hosted.append_file!` is `hostedAppendFile`.
hosted_method : Str -> Str
hosted_method = |name| {
	words = plain(name).split_on(".").fold([], |acc, part| acc.concat(part.split_on("_")))
	match words {
		[first, .. as rest] => Str.concat(lowered(first), Str.join_with(rest.map(capitalized), ""))
		[] => name
	}
}

lowered : Str -> Str
lowered = |word| {
	bytes = word.to_utf8()
	match bytes {
		[first, .. as rest] if first >= 'A' and first <= 'Z' => Str.from_utf8(List.concat([first + 32], rest)) ?? word
		_ => word
	}
}

## The Swift spelling of an argument or result type as the C ABI passes it:
## a Swift scalar, or the C type the header declares for it.
abi_swift_type : TypeTable, List(Named), U64 -> Try(Str, Str)
abi_swift_type = |table, names, type_id|
	match table.get(type_id) {
		RocU8 => Ok("UInt8")
		RocU16 => Ok("UInt16")
		RocU32 => Ok("UInt32")
		RocU64 => Ok("UInt64")
		RocI8 => Ok("Int8")
		RocI16 => Ok("Int16")
		RocI32 => Ok("Int32")
		RocI64 => Ok("Int64")
		RocBool => Ok("Bool")
		RocF64 => Ok("Double")
		RocBox(_) => Ok("RocBox?")
		_ => c_type(table, names, type_id)
	}

## A list of host-handle boxes (`List(Box(U64))`), as the compiler lays out
## the list's element and the box's payload. Every number here is a
## committed layout fact, not an assumption.
Handles : {
	inner_name : Str,
	inner_c : Str,
	inner_swift : Str,
	element_size : U64,
	element_alignment : U64,
	elements_refcounted : Bool,
	payload_size : U64,
	payload_alignment : U64,
}

## The handle list an argument is, `Err(NotHandles)` when it is not a list
## of boxes, or the generation error naming the entry point when it is one
## this glue cannot construct.
handle_list : TypeTable, Str, U64 -> Try(Try(Handles, [NotHandles]), Str)
handle_list = |table, name, type_id|
	match table.get(type_id) {
		RocList(element) =>
			match table.get(element) {
				RocBox(_) => Ok(Ok(handle_box(table, name, element)?))
				_ => Ok(Err(NotHandles))
			}
		_ => Ok(Err(NotHandles))
	}

## The layout facts of a `Box(int)` list element. Only a payload of a plain
## integer is supported: the host mints such a box and never releases its
## payload, so a payload holding a refcounted value would need a release
## this glue does not generate.
handle_box : TypeTable, Str, U64 -> Try(Handles, Str)
handle_box = |table, name, element| {
	inner = match table.get(element) {
		RocBox(payload) => payload
		_ => return Err("SwiftGlue: ${name} uses a list whose elements are not boxes")
	}
	(inner_name, inner_c, inner_swift) = match table.get(inner) {
		RocU8 => ("U8", "uint8_t", "UInt8")
		RocU16 => ("U16", "uint16_t", "UInt16")
		RocU32 => ("U32", "uint32_t", "UInt32")
		RocU64 => ("U64", "uint64_t", "UInt64")
		RocI8 => ("I8", "int8_t", "Int8")
		RocI16 => ("I16", "int16_t", "Int16")
		RocI32 => ("I32", "int32_t", "Int32")
		RocI64 => ("I64", "int64_t", "Int64")
		_ => return Err("SwiftGlue: ${name} uses a list of boxes of something other than an integer")
	}
	payload = table.layout(inner)
	if payload.contains_refcounted or table.is_refcounted(inner) {
		return Err("SwiftGlue: ${name} uses a list of boxes whose payload is refcounted")
	}
	elem = table.layout(element)
	Ok({
		inner_name,
		inner_c,
		inner_swift,
		element_size: elem.size(Pointer64),
		element_alignment: elem.alignment(Pointer64),
		elements_refcounted: table.is_refcounted(element),
		payload_size: payload.size(Pointer64),
		payload_alignment: payload.alignment(Pointer64),
	})
}

## How many bytes Roc keeps before a list's elements: the refcount word,
## and for refcounted elements the element-count word before it (so a
## seamless slice can release the elements of its whole allocation), padded
## to the element alignment (`allocateWithRefcount`,
## src/builtins/utils.zig).
list_header_bytes : Handles -> U64
list_header_bytes = |h| {
	required : U64
	required = if (h.elements_refcounted) 16 else 8
	required.max(h.element_alignment)
}

## How many bytes Roc keeps before a box's payload: the refcount word,
## padded to the payload alignment (ZigGlue's `allocateBox` with no
## refcounted payload).
box_header_bytes : Handles -> U64
box_header_bytes = |h| (8.U64).max(h.payload_alignment)

## The alignment Roc frees a box's allocation with.
box_alignment : Handles -> U64
box_alignment = |h| (8.U64).max(h.payload_alignment)

## One box's header and payload rounded up to its alignment: the stride of a
## host table of them.
box_stride : Handles -> U64
box_stride = |h| {
	raw = box_header_bytes(h) + h.payload_size
	a = box_alignment(h)
	((raw + a - 1) // a) * a
}

## The header's derived constants for one handle list, and assertions that
## the C types the host uses have the compiler's committed layout.
handle_asserts : Handles -> Str
handle_asserts = |h| {
	n = h.inner_name
	upper = "ROC_BOX_${n}"
	refcounted = if (h.elements_refcounted) "1" else "0"
	\\/// `List(Box(${n}))`, a list of host-handle boxes. From the compiler's
	\\/// committed layouts: an element is a box pointer (${h.element_size.to_str()} bytes, aligned
	\\/// ${h.element_alignment.to_str()}; refcounted: ${refcounted}), and the payload, ${n}, is ${h.payload_size.to_str()} bytes aligned
	\\/// ${h.payload_alignment.to_str()} and holds nothing refcounted.
	\\#define ${upper}_LIST_HEADER_BYTES ${list_header_bytes(h).to_str()}
	\\#define ${upper}_LIST_ELEMENTS_REFCOUNTED ${refcounted}
	\\#define ${upper}_HEADER_BYTES ${box_header_bytes(h).to_str()}
	\\#define ${upper}_ALIGNMENT ${box_alignment(h).to_str()}
	\\#define ${upper}_STRIDE ${box_stride(h).to_str()}
	\\_Static_assert(sizeof(RocBox) == ${h.element_size.to_str()}, "List(Box(${n})) element size");
	\\_Static_assert(_Alignof(RocBox) == ${h.element_alignment.to_str()}, "List(Box(${n})) element alignment");
	\\_Static_assert(sizeof(${h.inner_c}) == ${h.payload_size.to_str()}, "Box(${n}) payload size");
	\\_Static_assert(_Alignof(${h.inner_c}) == ${h.payload_alignment.to_str()}, "Box(${n}) payload alignment");
	\\_Static_assert(${upper}_HEADER_BYTES >= sizeof(intptr_t), "Box(${n}) header holds the refcount word");
	\\_Static_assert(${upper}_LIST_HEADER_BYTES >= (${upper}_LIST_ELEMENTS_REFCOUNTED + 1) * sizeof(intptr_t), "List(Box(${n})) header holds its count and refcount words");
	\\
	\\
}

## The Swift helpers for one handle list: the box layout and the list
## constructor, reading the header's constants.
handle_helpers : Handles -> Str
handle_helpers = |h| {
	n = h.inner_name
	t = h.inner_swift
	upper = "ROC_BOX_${n}"
	count_word = if (h.elements_refcounted)
		\\        // Elements are refcounted, so Roc keeps the element count in
		\\        // the word before the refcount.
		\\        (data - 2 * MemoryLayout<Int>.size).storeBytes(of: boxes.count, as: Int.self)
		\\
	else
		""
	\\
	\\/// `Box(${n})` as the compiler lays it out (`${upper}_*` in the header):
	\\/// a refcount word (1: unique) ends at the payload, the allocation starts
	\\/// `headerBytes` before it, and Roc frees the box with
	\\/// `roc_dealloc(payload - headerBytes, alignment)` when its last reference
	\\/// goes. A host that mints such boxes in a table of its own recognises
	\\/// that address in `roc_dealloc` and must not free it.
	\\enum RocBox${n} {
	\\    static let headerBytes = Int(${upper}_HEADER_BYTES)
	\\    static let alignment = Int(${upper}_ALIGNMENT)
	\\    /// One box, header and payload, rounded up to its alignment.
	\\    static let stride = Int(${upper}_STRIDE)
	\\
	\\    /// Write a unique box holding `value` into the `stride` bytes at
	\\    /// `allocation` (aligned to `alignment`) and return the box.
	\\    static func initialize(at allocation: UnsafeMutableRawPointer, _ value: ${t}) -> UnsafeMutableRawPointer {
	\\        let payload = allocation + headerBytes
	\\        (payload - MemoryLayout<Int>.size).storeBytes(of: 1, as: Int.self)
	\\        payload.storeBytes(of: value, as: ${t}.self)
	\\        return payload
	\\    }
	\\
	\\    /// The address `roc_dealloc` receives when Roc frees `box`.
	\\    static func allocation(of box: UnsafeMutableRawPointer) -> UnsafeMutableRawPointer { box - headerBytes }
	\\
	\\    /// The value `box` holds.
	\\    static func value(of box: UnsafeMutableRawPointer) -> ${t} { box.load(as: ${t}.self) }
	\\}
	\\
	\\extension RocList {
	\\    /// A new `List(Box(${n}))` holding `boxes` in order, uniquely owned by
	\\    /// whoever receives it; each box's reference moves into the list. The
	\\    /// allocation comes from `roc_alloc`: `${upper}_LIST_HEADER_BYTES`
	\\    /// header bytes ending in the refcount word (1, unique), then the box
	\\    /// pointers; the capacity is stored shifted left one bit.
	\\    static func ownedBoxes${n}(_ boxes: [UnsafeMutableRawPointer]) -> RocList {
	\\        if boxes.isEmpty { return .empty }
	\\        let header = Int(${upper}_LIST_HEADER_BYTES)
	\\        let width = MemoryLayout<UnsafeMutableRawPointer>.stride
	\\        let base = roc_alloc(header + boxes.count * width, max(MemoryLayout<Int>.size, MemoryLayout<UnsafeMutableRawPointer>.alignment))
	\\        let data = base + header
	\\        (data - MemoryLayout<Int>.size).storeBytes(of: 1, as: Int.self)
	\\${count_word}        for (i, box) in boxes.enumerated() { (data + i * width).storeBytes(of: box, as: UnsafeMutableRawPointer.self) }
	\\        return RocList(elements: data, length: boxes.count, capacity_or_alloc_ptr: boxes.count << 1)
	\\    }
	\\}
	\\
}

## The name the C glue gives an entry point's record type: `init_for_host`
## is `InitForHost`, and `ask_for_host!` is `AskForHost`.
record_name : Str -> Str
record_name = |name| Str.join_with(plain(name).split_on("_").map(capitalized), "")

## `event_for_host` is `eventForHost`, and `work_for_host!` is `workForHost`.
camel : Str -> Str
camel = |name|
	match plain(name).split_on("_") {
		[first, .. as rest] => Str.concat(first, Str.join_with(rest.map(capitalized), ""))
		[] => name
	}

## A Roc name without the `!` an effectful one ends with.
plain : Str -> Str
plain = |name| if (name.ends_with("!")) Str.from_utf8(name.to_utf8().drop_last(1)) ?? name else name

capitalized : Str -> Str
capitalized = |word| {
	bytes = word.to_utf8()
	match bytes {
		[first, .. as rest] if first >= 'a' and first <= 'z' => Str.from_utf8(List.concat([first - 32], rest)) ?? word
		_ => word
	}
}

expect origin_header.starts_with("// Generated by glue/SwiftGlue.roc. Do not edit.\n") and origin_header.contains("Copyright © 2026 Luke Boswell,") and origin_header.contains("Universal Permissive License v1.0 (see LICENSES/UPL-1.0.txt).\n")
expect record_name("init_for_host") == "InitForHost"
expect record_name("ask_for_host!") == "AskForHost"
expect camel("event_for_host") == "eventForHost"
expect camel("work_for_host!") == "workForHost"
expect swift_base("pair_for_host", "roc_pair") == "pair"
expect swift_base("pair_for_host", "pair_symbol") == "pair_for_host"
expect hosted_method("Hosted.append_file!") == "hostedAppendFile"
expect hosted_method("Hosted.mint!") == "hostedMint"
expect field_property("warm_up") == "warmUp"
expect field_property("_1") == "f1"
expect field_type_segment("warm_up") == "WarmUp"
expect field_type_segment("_0") == "F0"
expect escaped(field_property("default")) == "`default`"
expect label("default") == "default" and label("inout") == "`inout`"
expect c_member("int") == "int_" and c_member("self") == "self_" and c_member("count") == "count"
expect is_tuple_field("_12") and !is_tuple_field("_") and !is_tuple_field("_a")
expect argument_context("pair", "pair_for_host", 1, 0).name == "Pair"
expect argument_context("pair", "pair_for_host", 2, 1).name == "PairArg1"
expect is_type_segment("Entry") and !is_type_segment("String") and !is_type_segment("RocList") and !is_type_segment("entry")
expect namespaces([{ shape: 0, name: "A.B.C", type_id: 0, origin: "", kind: Record }, { shape: 1, name: "A", type_id: 1, origin: "", kind: Record }], []) == ["A.B"]

expect swift_type_name("View") == "RocView" and swift_type_name("View.Attr") == "RocView.Attr" and swift_type_name("Viewed") == "Viewed" and swift_type_name("Foo.View") == "Foo.View"
expect checked_name([], "RocView.Attr", "the Roc type `View.Attr`") == Ok("RocView.Attr")
expect checked_name([], "RocView", "the Roc type `RocView`").is_err()

## A typed box nests like a named type, and is declared, so a type nested in it needs no
## namespace of the same name.
expect namespaces([{ shape: 0, name: "Held.Part", type_id: 0, origin: "", kind: Record }], [{ name: "Page.Held", shape: 1, origin: "" }, { name: "Held", shape: 2, origin: "" }]) == ["Page"]

## A record `{ name : Str, count : U64, ratio : Dec }` named `Rec`, laid out as the
## compiler commits it: `ratio` at 0, `count` at 16, `name` at 24.
rec_table : TypeTable
rec_table = {
	scalar = |size, alignment| { size32: size, alignment32: alignment, size64: size, alignment64: alignment, contains_refcounted: Bool.False, details: AbiBuiltin }
	field = |name, type_id, offset, size, alignment, original_index| { alignment32: alignment, alignment64: alignment, is_padding: Bool.False, name, offset32: offset, offset64: offset, original_index, size32: size, size64: size, type_id }
	str = { size32: 12, alignment32: 4, size64: 24, alignment64: 8, contains_refcounted: Bool.True, details: AbiBuiltin }
	fields = [field("ratio", 2, 0, 16, 16, 2), field("count", 1, 16, 8, 8, 0), field("name", 0, 24, 24, 8, 1)]
	TypeTable.from_list([
		{ repr: RocStr, layout: str, rc: RcRefcounted, shape_id: 0 },
		{ repr: RocU64, layout: scalar(8, 8), rc: RcNoop, shape_id: 1 },
		{ repr: RocDec, layout: scalar(16, 16), rc: RcNoop, shape_id: 2 },
		{
			repr: RocRecord({ name: "Rec", anonymous: Bool.False, fields: fields.map(|f| { is_padding: f.is_padding, name: f.name, type_id: f.type_id }) }),
			layout: { size32: 48, alignment32: 16, size64: 48, alignment64: 16, contains_refcounted: Bool.True, details: AbiRecord({ fields: fields }) },
			rc: RcRefcounted,
			shape_id: 3,
		},
		{ repr: RocI128, layout: scalar(16, 16), rc: RcNoop, shape_id: 4 },
	])
}

expect {
	want =
		\\typedef struct {
		\\    RocDec ratio;
		\\    uint64_t count;
		\\    RocStr name;
		\\} Roc_Rec;
		\\_Static_assert(sizeof(Roc_Rec) == 48, "Roc_Rec size");
		\\_Static_assert(_Alignof(Roc_Rec) == 16, "Roc_Rec alignment");
		\\_Static_assert(offsetof(Roc_Rec, count) == 16, "Roc_Rec.count offset");
		\\_Static_assert(offsetof(Roc_Rec, name) == 24, "Roc_Rec.name offset");
		\\
	names = named_records(rec_table, [], [], { name: "Unused", place: "unused" }, 3) ?? []
	got = Str.join_with(names.map(|n| record_struct(rec_table, names, n) ?? "refused"), "")
	got == "${want}\n"
}

## The record's Swift value type: properties in field-name order, and the
## conversions read, make and release each field through the core.
expect {
	names = named_records(rec_table, [], [], { name: "Unused", place: "unused" }, 3) ?? []
	got = Str.join_with(names.map(|n| value_struct(rec_table, names, n) ?? "refused"), "")
	got.contains("struct Rec: Equatable, Hashable, Sendable {\n    let count: UInt64\n    let name: String\n    let ratio: Decimal\n}\n")
		and got.contains("        self.init(\n            count: rocValue.count,\n            name: RocCore.readStr(rocValue.name),\n            ratio: RocCore.readDec(rocValue.ratio))\n")
		and got.contains("        rocValue.name = RocCore.makeStr(self.name)\n")
		and got.contains("    static func release(_ rocValue: Roc_Rec) {\n        RocCore.releaseStr(rocValue.name)\n    }\n")
}

## A refused type fails the generation with its name.
expect c_type(rec_table, [], 4) == Err("SwiftGlue: I128 is not supported")

expect try_payloads({ name: "Try", tags: [{ name: "Err", payload: [1] }, { name: "Ok", payload: [2] }] }) == Ok({ ok: 2, err: 1 })
expect try_payloads({ name: "Result", tags: [{ name: "Err", payload: [1] }, { name: "Ok", payload: [2] }] }) == Err(NotTry)
expect is_anonymous_union({ name: "OneOrPlain", tags: [{ name: "One", payload: [0] }, { name: "Plain", payload: [] }] })
expect !is_anonymous_union({ name: "Tree", tags: [{ name: "Leaf", payload: [0] }, { name: "Node", payload: [2, 2] }] })

## `Maybe := [Nothing, Just(Str)]` as the compiler lays it out: the payload at 0, the
## one-byte discriminant at 24 (`Just` 0, `Nothing` 1, in tag-name order).
maybe_table : TypeTable
maybe_table = {
	str = { size32: 12, alignment32: 4, size64: 24, alignment64: 8, contains_refcounted: Bool.True, details: AbiBuiltin }
	tag = |name, discriminant, payload, size| { discriminant, name, payload, payload_fields: [], payload_alignment32: 4, payload_alignment64: 8, payload_size32: size, payload_size64: size }
	TypeTable.from_list([
		{ repr: RocStr, layout: str, rc: RcRefcounted, shape_id: 0 },
		{
			repr: RocTagUnion({ name: "Maybe", tags: [{ name: "Just", payload: [0] }, { name: "Nothing", payload: [] }] }),
			layout: {
				size32: 16,
				alignment32: 4,
				size64: 32,
				alignment64: 8,
				contains_refcounted: Bool.True,
				details: AbiTagUnion({ discriminant_offset32: 12, discriminant_offset64: 24, discriminant_size: 1, has_payload: Bool.True, tags: [tag("Just", 0, [0], 24), tag("Nothing", 1, [], 0)] }),
			},
			rc: RcRefcounted,
			shape_id: 1,
		},
	])
}

## The union's C struct: the payload union, then the discriminant, asserted at its offset.
expect {
	names = named_records(maybe_table, [], [], { name: "Unused", place: "unused" }, 1) ?? []
	got = Str.join_with(names.map(|n| union_struct(maybe_table, names, n) ?? "refused"), "")
	got == "typedef struct {\n    union {\n        RocStr Just;\n    } payload;\n    uint8_t discriminant;\n} Roc_Maybe;\n_Static_assert(sizeof(Roc_Maybe) == 32, \"Roc_Maybe size\");\n_Static_assert(_Alignof(Roc_Maybe) == 8, \"Roc_Maybe alignment\");\n_Static_assert(offsetof(Roc_Maybe, discriminant) == 24, \"Roc_Maybe.discriminant offset\");\n\n"
}

## The union's Swift enum: camelCase cases in tag-name order, read, made and released by
## discriminant through the core.
expect {
	names = named_records(maybe_table, [], [], { name: "Unused", place: "unused" }, 1) ?? []
	got = Str.join_with(names.map(|n| union_value(maybe_table, names, n) ?? "refused"), "")
	got.contains("enum Maybe: Equatable, Hashable, Sendable {\n    case just(String)\n    case nothing\n}\n")
		and got.contains("        case 0: self = .just(RocCore.readStr(rocValue.payload.Just))\n        case 1: self = .nothing\n")
		and got.contains("        case .just(let p0):\n            rocValue.payload.Just = RocCore.makeStr(p0)\n            rocValue.discriminant = 0\n")
		and got.contains("        switch rocValue.discriminant {\n        case 0:\n            RocCore.releaseStr(rocValue.payload.Just)\n        case 1: break\n        // The C type holds every discriminant value, but Roc writes only these.\n        default: fatalError(\"Roc: \\(rocValue.discriminant) is not a discriminant of `Maybe`\")\n        }\n")
}

## A tag's Swift case is camelCase, in backticks when Swift reserves it.
expect escaped(lowered("TooBig")) == "tooBig" and escaped(lowered("Default")) == "`default`"

## The record's view class: one property per field in field-name order, each read in
## place at the field's committed offset, inside the allocation the view holds.
expect {
	names = named_records(rec_table, [], [], { name: "Unused", place: "unused" }, 3) ?? []
	got = Str.join_with(names.map(|n| record_view(rec_table, names, n) ?? "refused"), "")
	got.contains("extension Rec {\n    /// A view of `Rec` in place, holding one reference to the\n")
		and got.contains("\n    final class View: RocViewElement, @unchecked Sendable {\n")
		and got.contains("        init(at: UnsafeRawPointer, in anchor: RocAnchor) {\n            anchor.retain()\n")
		and got.contains("        deinit { rocAnchor.release() }\n")
		and got.contains("        static var rocElements: RocElements { .refcounted { Rec.release($0.load(as: Roc_Rec.self)) } }\n")
		and got.contains("        var count: UInt64 { UInt64.rocView(at: (rocAt + 16), in: rocAnchor) }\n\n        var name: RocStrView { RocStrView.rocView(at: (rocAt + 24), in: rocAnchor) }\n\n        var ratio: Decimal { Decimal.rocView(at: rocAt, in: rocAnchor) }\n")
}

## The union's view class reads the discriminant at its offset into `Maybe.Viewed`, whose
## heap payloads are views.
expect {
	names = named_records(maybe_table, [], [], { name: "Unused", place: "unused" }, 1) ?? []
	got = Str.join_with(names.map(|n| union_view(maybe_table, names, n) ?? "refused"), "")
	got.contains("extension Maybe {\n")
		and got.contains("    enum Viewed: Sendable {\n        case just(RocStrView)\n        case nothing\n    }\n")
		and got.contains("\n    final class View: RocViewElement, @unchecked Sendable {\n")
		and got.contains("        var value: Maybe.Viewed {\n            let discriminant = (rocAt + 24).load(as: UInt8.self)\n            switch discriminant {\n            case 0: return .just(RocStrView.rocView(at: rocAt, in: rocAnchor))\n            case 1: return .nothing\n")
}

## A view the glue declares must not share a name with a declared type.
expect {
	named = |name, shape| { shape, name, type_id: shape, origin: "`${name}`", kind: Union }
	view_collision([named("Foo", 0), named("Foo.Viewed", 1)]) == Err("SwiftGlue: `Foo.Viewed`, a view the glue declares for `Foo`, is also `Foo.Viewed`")
		and view_collision([named("Foo", 0), named("Bar", 1)]) == Ok({})
}

## `Shape := [Labeled({ a : Str, b : U64 }), Plain, Two(U64, Str)]` as the compiler lays it
## out: each payload at 0 (`Two`'s `_0` at 0 and `_1` at 8), the discriminant at 32.
shape_table : TypeTable
shape_table = {
	field = |name, type_id, offset, size, original_index| { alignment32: 4, alignment64: 8, is_padding: Bool.False, name, offset32: offset, offset64: offset, original_index, size32: size, size64: size, type_id }
	str = { size32: 12, alignment32: 4, size64: 24, alignment64: 8, contains_refcounted: Bool.True, details: AbiBuiltin }
	u64 = { size32: 8, alignment32: 8, size64: 8, alignment64: 8, contains_refcounted: Bool.False, details: AbiBuiltin }
	labels = [field("a", 0, 0, 24, 0), field("b", 1, 24, 8, 1)]
	two = [field("_0", 1, 0, 8, 0), field("_1", 0, 8, 24, 1)]
	tag = |name, discriminant, payload, payload_fields| { discriminant, name, payload, payload_fields, payload_alignment32: 4, payload_alignment64: 8, payload_size32: 32, payload_size64: 32 }
	TypeTable.from_list([
		{ repr: RocStr, layout: str, rc: RcRefcounted, shape_id: 0 },
		{ repr: RocU64, layout: u64, rc: RcNoop, shape_id: 1 },
		{
			repr: RocRecord({ name: "", anonymous: Bool.True, fields: labels.map(|f| { is_padding: f.is_padding, name: f.name, type_id: f.type_id }) }),
			layout: { size32: 32, alignment32: 4, size64: 32, alignment64: 8, contains_refcounted: Bool.True, details: AbiRecord({ fields: labels }) },
			rc: RcRefcounted,
			shape_id: 2,
		},
		{
			repr: RocTagUnion({ name: "Shape", tags: [{ name: "Labeled", payload: [2] }, { name: "Plain", payload: [] }, { name: "Two", payload: [1, 0] }] }),
			layout: {
				size32: 40,
				alignment32: 4,
				size64: 40,
				alignment64: 8,
				contains_refcounted: Bool.True,
				details: AbiTagUnion({ discriminant_offset32: 32, discriminant_offset64: 32, discriminant_size: 1, has_payload: Bool.True, tags: [tag("Labeled", 0, [2], []), tag("Plain", 1, [], []), tag("Two", 2, [1, 0], two)] }),
			},
			rc: RcRefcounted,
			shape_id: 3,
		},
	])
}

## The memo input walks `union_cases`, the C struct `union_struct` (and a labelled payload's
## record, `record_struct`): every member the comparison names is one C declares, and it
## names one for each C member a payload has, so the two cannot disagree.
expect {
	named = named_records(shape_table, [], [], { name: "Unused", place: "unused" }, 3) ?? []
	names = named.map(|n| if (n.shape == 2) { ..n, kind: Fields } else n)
	shape = named_of(shape_table, names, 3)
	c = Str.join_with(names.map(|n| (if (n.shape == 3) union_struct(shape_table, names, n) else record_struct(shape_table, names, n)) ?? "refused"), "")
	members = (union_cases(shape_table, names, shape) ?? []).map(|k| k.payloads.map(|p| p.member))
	memo = memo_conformance(shape_table, names, shape) ?? "refused"
	in_c = |member|
		match member.split_on(".") {
			[tag] => c.contains(" ${tag};\n")
			[tag, field] => c.contains(" ${tag};\n") and c.contains(" ${field};\n")
			_ => Bool.False
		}
	members == [["Labeled.a", "Labeled.b"], [], ["Two._0", "Two._1"]]
		and members.all(|tag| tag.all(in_c))
		and c.contains("        Roc_Shape_Labeled Labeled;\n")
		and c.contains("            uint64_t _0;\n            RocStr _1;\n        } Two;\n")
		and c.contains("    RocStr a;\n    uint64_t b;\n} Roc_Shape_Labeled;\n")
		and memo.contains("        case 0: return RocCore.sameMemory(a.payload.Labeled.a, b.payload.Labeled.a) && a.payload.Labeled.b == b.payload.Labeled.b\n        case 1: return true\n        case 2: return a.payload.Two._0 == b.payload.Two._0 && RocCore.sameMemory(a.payload.Two._1, b.payload.Two._1)\n")
		and memo.contains("        case 1: break\n")
		and memo.contains("        default: fatalError(\"Roc: \\(value.discriminant) is not a discriminant of `Shape`\")\n")
}

## `Step := { held : Box(Held), other : Box({ n : Str }) }`, with `Held := { name : Str }`: a box
## of a named record and a box of an anonymous one, as the compiler lays them out.
box_table : TypeTable
box_table = {
	str = { size32: 12, alignment32: 4, size64: 24, alignment64: 8, contains_refcounted: Bool.True, details: AbiBuiltin }
	box = { size32: 4, alignment32: 4, size64: 8, alignment64: 8, contains_refcounted: Bool.True, details: AbiBuiltin }
	field = |name, type_id, offset, size, original_index| { alignment32: 4, alignment64: 8, is_padding: Bool.False, name, offset32: offset, offset64: offset, original_index, size32: size, size64: size, type_id }
	held = [field("name", 0, 0, 24, 0)]
	anonymous = [field("n", 0, 0, 24, 0)]
	step = [field("held", 2, 0, 8, 0), field("other", 4, 8, 8, 1)]
	TypeTable.from_list([
		{ repr: RocStr, layout: str, rc: RcRefcounted, shape_id: 0 },
		{
			repr: RocRecord({ name: "Held", anonymous: Bool.False, fields: held.map(|f| { is_padding: f.is_padding, name: f.name, type_id: f.type_id }) }),
			layout: { size32: 12, alignment32: 4, size64: 24, alignment64: 8, contains_refcounted: Bool.True, details: AbiRecord({ fields: held }) },
			rc: RcRefcounted,
			shape_id: 1,
		},
		{ repr: RocBox(1), layout: box, rc: RcRefcounted, shape_id: 2 },
		{
			repr: RocRecord({ name: "", anonymous: Bool.True, fields: anonymous.map(|f| { is_padding: f.is_padding, name: f.name, type_id: f.type_id }) }),
			layout: { size32: 12, alignment32: 4, size64: 24, alignment64: 8, contains_refcounted: Bool.True, details: AbiRecord({ fields: anonymous }) },
			rc: RcRefcounted,
			shape_id: 3,
		},
		{ repr: RocBox(3), layout: box, rc: RcRefcounted, shape_id: 4 },
		{
			repr: RocRecord({ name: "Step", anonymous: Bool.False, fields: step.map(|f| { is_padding: f.is_padding, name: f.name, type_id: f.type_id }) }),
			layout: { size32: 8, alignment32: 4, size64: 16, alignment64: 8, contains_refcounted: Bool.True, details: AbiRecord({ fields: step }) },
			rc: RcRefcounted,
			shape_id: 5,
		},
	])
}

## A box of a named record is a Swift type of that name; a box of an anonymous one is the
## shared `RocOpaqueBox`.
expect typed_box_name(box_table, box_table.get(2)) == Ok("Held") and typed_box_name(box_table, box_table.get(4)) == Err(Untyped)
expect is_untyped_box(box_table)(box_table.get(4)) and !is_untyped_box(box_table)(box_table.get(2))

## The typed boxes a signature reaches, each once, through a record's fields.
expect typed_boxes(box_table, [], [5, 2]) == Ok([{ name: "Held", shape: 1, origin: "the opaque box of `Held`" }])

## A typed box may not take a declared type's name.
expect {
	declared = [{ shape: 9, name: "Held", type_id: 9, origin: "the Roc type `Held`", kind: Record }]
	typed_boxes(box_table, declared, [2]) == Err("SwiftGlue: two types are both named `Held`: the Roc type `Held` and the opaque box of `Held`")
}

## In a record field, a typed box is read into its own type and passed back by its pointer.
expect {
	typed = value(box_table, [], 2) ?? { swift: "refused", c: "", read: |e| e, make: |e| e, release: Plain }
	untyped = value(box_table, [], 4) ?? { swift: "refused", c: "", read: |e| e, make: |e| e, release: Plain }
	typed.swift == "Held" and (typed.read)("x") == "Held(taking: x)" and (typed.make)("x") == "x.handedOff()"
		and untyped.swift == "RocOpaqueBox" and (untyped.read)("x") == "RocOpaqueBox(taking: x)"
}

## A wrapper takes a typed box as its type, consuming it, and passes its pointer; its lending
## variant lends one of that type only, borrowed; a box returned bare comes back as its type.
expect {
	reads = procedure(box_table, [], "name_for_host", "roc_name", [2], 0) ?? { swift: "refused", viewed: Bool.False }
	steps = procedure(box_table, [], "next_for_host", "roc_next", [2], 2) ?? { swift: "refused", viewed: Bool.False }
	reads.swift.contains("    static func name(_ arg0: consuming Held) -> String {\n        let result = roc_name(arg0.handedOff())\n")
		and reads.swift.contains("    static func name(lending arg0: borrowing Held) -> String {\n        name(Held(taking: arg0.lent()))\n    }\n")
		and steps.swift.contains("    static func next(_ arg0: consuming Held) -> Held {\n        Held(taking: roc_next(arg0.handedOff()))\n    }\n")
		and !steps.swift.contains("lending")
}

## A typed box's Swift type nests like a named type, is noncopyable, and only the glue reads its
## pointer.
expect {
	top = typed_box_decl({ name: "Held", shape: 1, origin: "" }, "roc_held_drop")
	nested = typed_box_decl({ name: "Page.Held", shape: 1, origin: "" }, "roc_held_drop")
	top.contains("\nstruct Held: ~Copyable, Hashable, @unchecked Sendable {\n    fileprivate let pointer: UnsafeMutableRawPointer\n\n    fileprivate init(taking box: RocBox?) {\n")
		and nested.starts_with("\nextension Page {\n")
		and nested.contains("\n    struct Held: ~Copyable, Hashable, @unchecked Sendable {\n        fileprivate let pointer: UnsafeMutableRawPointer\n")
		and top.contains("    fileprivate consuming func handedOff() -> UnsafeMutableRawPointer {\n        let pointer = self.pointer\n        discard self\n        return pointer\n    }\n")
		and top.contains("    deinit {\n        #if DEBUG\n            _ = RocUnhanded.freed.add(1, ordering: .relaxed)\n        #endif\n        roc_held_drop(pointer)\n    }\n")
}

## A typed box is noncopyable, and so is a record holding one; an untyped box, and a record
## holding none, are not.
expect noncopyable(box_table, 2) and noncopyable(box_table, 5) and !noncopyable(box_table, 4) and !noncopyable(box_table, 1)

## A record holding a typed box moves: no `Equatable` or `Hashable`, and making its Roc value
## consumes it. One holding none keeps them.
expect {
	step = { shape: 5, name: "Step", type_id: 5, origin: "", kind: Record }
	held = { shape: 1, name: "Held", type_id: 1, origin: "", kind: Record }
	moves = value_struct(box_table, [step], step) ?? "refused"
	stays = value_struct(box_table, [held], held) ?? "refused"
	moves.contains("\nstruct Step: ~Copyable, Sendable {\n") and moves.contains("    consuming func makeRoc() -> Roc_Step {\n")
		and stays.contains("\nstruct Held: Equatable, Hashable, Sendable {\n") and stays.contains("    func makeRoc() -> Roc_Held {\n")
}
