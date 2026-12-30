# Typed Swift glue for Roc

`SwiftGlue.roc` is a `roc glue` script for Swift hosts. Swift calls Roc with plain Swift
values: structs, enums, `String`, arrays, `Decimal` and `Result`. The glue builds Roc's values,
makes the call, copies the result back and releases Roc's memory.

It is [Luke Boswell's `SwiftGlue.roc`](https://github.com/lukewilliamboswell/roc-native-macos/blob/1b4142f6f5ceea9915662bfb3568bdb12b0230c9/glue/SwiftGlue.roc),
vendored from roc-native-macos at `1b4142f` and extended for typed values.
Copyright © 2026 Luke Boswell. Universal Permissive License v1.0
([`LICENSES/UPL-1.0.txt`](../LICENSES/UPL-1.0.txt)).

Tested with the Roc nightly pinned in `roc/NIGHTLY`, on 64-bit Apple targets. A 32-bit host is
refused.

## Use

Paths below are from the repository's root. Generate the glue for a platform:
<!-- snippet: glue/typed/run.sh#glue -->
```sh
"$roc" glue "$here/../SwiftGlue.roc" "$work" "$here/platform.roc" > /dev/null
```

It writes two files:

- `roc_swift_abi.h`: the C types and symbols, with static assertions on every layout. Use it as
  the Swift target's bridging header. You should not need its types.
- `RocGlue.swift`: the Swift types and functions you call. Do not edit it.

Given this in the platform:
<!-- snippet: glue/typed/platform.roc#attempt-provided -->
```roc
"roc_attempt": attempt_for_host,
```
<!-- snippet: glue/typed/platform.roc#attempt -->
```roc
attempt_for_host : U64 -> Try(Str, [TooBig(U64), Zero])
attempt_for_host = |n| attempt(n)
```
Swift calls it with Swift values:
<!-- snippet: glue/typed/Harness/main.swift#attempt -->
```swift
expectEqual(Roc.attempt(3), .success("3"), "attempt ok")
expectEqual(Roc.attempt(0), .failure(.zero), "attempt zero")
expectEqual(Roc.attempt(12), .failure(.tooBig(12)), "attempt big")
```
A `Try` of a record comes back as a struct named after the function:
<!-- snippet: glue/typed/platform.roc#lookup -->
```roc
lookup_for_host : U64 -> Try({ a : Str, b : U64 }, [Bad(Str), Missing])
lookup_for_host = |n| lookup(n)
```
<!-- snippet: glue/typed/Harness/main.swift#lookup -->
```swift
expectEqual(Roc.lookup(4), .success(LookupResultOk(a: "4", b: 8)), "lookup ok")
expectEqual(Roc.lookup(0), .failure(.missing), "lookup missing")
expectEqual(Roc.lookup(12), .failure(.bad("12")), "lookup bad")
```

The host defines these symbols, as any Roc host does: `roc_alloc`, `roc_realloc`,
`roc_dealloc`, `roc_dbg`, `roc_expect_failed` and `roc_crashed`.
`typed/Harness/Accounting.swift` is a working example.

## Supported shapes

- `Bool`, the 8- to 64-bit integers, `F64`, `Dec`, `Str`
- `List(T)`
- records and tuples
- tag unions, including recursive ones and `Try`
- `{}` as an argument (nothing is passed), and a tag whose one payload is `{}`
- a type named `View`, which Swift gets as `RocView`, so it does not hide SwiftUI's `View`
- opaque boxes, and lists of boxes of an integer (host handles)
- an opaque box as a record field (`RocOpaqueBox`)
- a typed opaque box: a box of a named record (`Box(Held)`, with `Held := { … }`) is a Swift
  type of its own, named as the record is (`Held`), wherever it appears. Only the glue makes or
  opens one, so a box of one kind cannot be passed where another is taken. A box of an anonymous
  record stays `RocOpaqueBox`; the `…Guarded` twins take Roc's own C values (`RocBox?`).
- a type that holds itself through a list (a tree's children,
  `[Element({ kids : List(Self), … }), Text(Str)]`). To hand a recursive union to the host
  opaque, box a record holding it (`Box({ run : Handler })`).

Hosted functions take the same shapes, except lists of boxes. One may take boxes only if it returns a record
that hands every one of them back, since the host could not free them. They may also return
`{}` or a box of an integer.

## Refusals

Anything else fails generation with a message that names it. Nothing is skipped silently.

- `Dict` and `Set`
- `F32`, the 128-bit integers and SIMD vectors
- functions and opaque types
- provided data (only provided procedures work)
- a tag union of one tag without a payload
- a `Try` whose error is not a record, tuple or tag union (Swift's `Result` needs an `Error`)
- two types, fields or wrapper functions that would get the same name in Swift or C
- a type name that Swift or the generated code already uses, or one starting with `Roc`
- a tag whose Swift case would be a member the glue declares on its enum (`makeRoc`,
  `release`, `sameMemory`, `rocSameMemory`, `rocAllocations`, `rocRelease`)
- a typed box whose name a declared type has, or a generic named record boxed at two
  instantiations (one Swift type could not keep them apart: box a named record of its own for each)

Roc itself does not allow optional (`?:`) record fields in host-bound types.

## Names

- A provided function is named after its symbol, without `roc_`: `roc_open_order` is
  `Roc.openOrder`. A symbol without the prefix uses the Roc name.
- A named Roc type keeps its name. `Order.Line` nests in Swift.
- A Roc name that more than one named type has (a generic type at two instantiations) gets
  the compiler's suffix on each (`NodeType452`). Only the types the glue names count: a type
  behind a box is never named, so a generic type boxed at many instantiations and read by value
  at one keeps its plain name there.
- An anonymous type is named after where it first appears: a function's one argument after the
  function (`roc_lookup`'s would be `Lookup`), several as `LookupArg0`, `LookupArg1`, and its
  result as `LookupResult`. A type in field `f` of `R` is `R.F`. A `Try`'s types are `<Name>Ok`
  and `<Name>Err` (`LookupResultOk`).
- Because of this, the order of `provides` can change a name. Name a type in Roc to keep its
  Swift name stable.
- Properties are camelCase, in alphabetical order of the Roc field names (the compiler does not
  report source order). A tuple's elements are `f0`, `f1`.
- A tag whose one payload is an anonymous record is a case with labels:
  `Rename({ title : Str })` is `case rename(title: String)`.
- Roc doc comments are not carried over.

## The value layer (the default)

Records become structs and tag unions become enums. All are `Equatable`, `Hashable` and
`Sendable`. `Try` becomes `Result`. `Str` is `String`, `List(T)` is an array and `Dec` is
`Decimal`. Passing a `Decimal` that `Dec` cannot hold exactly stops the program and names the
value. A `List(U8)` is `[UInt8]`, copied in one go.

## The view layer (opt-in)

Views read Roc's data in place instead of copying it. Use them when a result is large or lives a
long time and copying costs too much.

- A function whose result would be converted, other than a `List(U8)`, also has a `…View`
  variant: `Roc.lookupView`.
- Each record, tuple and tag union has a view class nested in it: `LookupResultOk.View`. A `Try`
  returned by `roc_lookup` has `LookupResult.View`. A tag union view's `value` is an enum you can
  switch over.
- `Str` is `RocStrView` (`String(view)`, or `.utf8` in place). `List(T)` is `RocListView`, a
  `RandomAccessCollection`.
- Each view holds one Roc reference and drops it in `deinit`. A view you get from another view
  holds its own, so it can outlive its parent.
- Views are `Sendable`.

## Ownership

You only need these rules for boxes, views and `…Guarded` calls. The value layer handles the
rest.

- Roc's reference counts are atomic. So are the glue's changes to them.
- A provided function takes ownership of its arguments. After the call, do not use or release a
  box you passed in, or a `RocList` you passed to a `…Guarded` call.
- A value wrapper copies the result and releases Roc's, so you own nothing.
- An opaque box that Roc returns is yours. The only way to release it is to pass it back to Roc.
- An opaque box in a record field Roc returns is yours, as a `RocOpaqueBox`. Pass its `pointer`
  back to Roc exactly once; that is the only way to release it. A function returning one has no
  `…View` variant.
- A value that holds opaque boxes (a `Tree.Node`, whose handlers are boxes) cannot be released
  by the host either: the glue cannot open the boxes to release them. Pass the value back to Roc
  to be dropped, through a provided function that takes it.
- To a function that only reads a box, lend it: each provided procedure taking a box has a
  `lending:` variant (`Roc.heldName(lending: box)`), which adds a reference for the call to take,
  and you keep yours. What Roc hands out of a lent box is shared with it: a memo input read from
  a model (an `…Owned` variant, `Roc.screenInputOwned(lending: held)` in `packages/view`'s memo
  example) is held by the model and by you.
- A hosted function receives ownership of its arguments. The generated export copies them into
  Swift values and releases Roc's. A box is passed as it is, and the result must hand it back.
- What a hosted function returns moves to Roc.

### Memo inputs

Every record, tuple and tag union the glue declares conforms to `RocMemoInput` (a `Try` through
its namespace: `AttemptResult` for `roc_attempt`), so a host can hold a Roc value and tell
whether it moved without reading it. A type holding a typed box has no conformance.

- `RocOwned<T>` holds one reference to each allocation a Roc value holds, and drops them in
  `deinit`. It is noncopyable, and only the glue makes one: a provided procedure whose result is
  a memo input has an `…Owned` variant (`Roc.lookupOwned(3) -> RocOwned<LookupResult>`).
  `retained()` is a second owner of the same memory. Dropping one is safe on any thread whose
  `roc_dealloc` is
  ([roc-native-macos#16](https://github.com/lukewilliamboswell/roc-native-macos/issues/16)).
- A tag union an `…Owned` variant returns, each tag carrying nothing or one declared type, has
  `Cases`, and `RocOwned.cases()` opens a held value into them, each payload a `RocOwned` of its
  own: `[Behind, Showing(input)]` opens to `.behind` or `.showing(RocOwned<input>)`.
- `T.sameMemory(a, b)` compares two owned values field by field in the generated layout: numbers
  and tags by value, `Str`, `List` and `Box` by their words, a small `Str` by its text. While one
  value is held, equal memory is the same value; unequal memory may still be an equal value,
  which costs a remake, never a wrong answer.
- That a memo's function is pure is `packages/view`'s `Memo.of`'s rule, not the glue's.
- `rocRefcounts` is for tests: the refcount of each allocation the value holds directly.

## Hosted functions

If the platform has hosted functions, define a type named `RocHosted` that conforms to the
generated `RocHostedFunctions` protocol. It takes and returns Swift types. For this hosted
function:
<!-- snippet: glue/typed/Host.roc#greet -->
```roc
greet! : Str => Str
```
the host gives `hostGreet` (with the fixture's other hosted functions):
<!-- snippet: glue/typed/Harness/main.swift#hosted -->
```swift
/// The fixture platform's hosted functions.
enum RocHosted: RocHostedFunctions {
    static func hostGreet(_ arg0: String) -> String { "hello " + arg0 }
    // Unchecked: the harness and the Roc it calls run on one thread.
    nonisolated(unsafe) static var kept: [(Kinded, UInt64)] = []
    static func hostKeep(_ arg0: Kinded, _ arg1: UInt64) { kept.append((arg0, arg1)) }
    static func hostReversed(_ arg0: [UInt8]) -> [UInt8] { arg0.reversed() }
    static func hostMatched(_ arg0: RocBox, _ arg1: RocBox) -> Roc_HostedMatchedResult {
        Roc_HostedMatchedResult(one: arg0, other: arg1, alike: arg0 == arg1)
    }
}
```

## Guarded calls

Each provided function also has a `…Guarded` variant. It takes a jump point and works on Roc's
own C values, not Swift values: build a `List(U8)` with `RocList.ownedBytes`, read one with
`.bytes` and release it with `releaseBytes()`. Calling `roc_guard_unwind` on the same thread
(from `roc_crashed`, say) returns from that call instead of ending the process. It abandons
everything the call held, so only do this if you then throw away that call's whole heap.

## Tests

`glue/typed/` is a fixture platform with a provided function for each supported shape, and a
Swift harness that round-trips them, counting allocations, so a leak or a double free fails. The
shapes in `glue/typed/refused/` must be refused. `MemoShapes` is a memo input of every shape
`sameMemory` compares; each of its fields moved alone must compare moved. It needs an Apple
silicon Mac with Xcode (Swift 6).

- `mise run glue-test`: the fixture.
- `mise run roc -- test glue/SwiftGlue.roc`: the script's own `expect`s (also in
  `mise run roc-test`).
