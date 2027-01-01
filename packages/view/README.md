# view

A screen as plain data. An app's `view` makes a `View` from its model. A diff turns two
views into patches (changes to the screen). The host, the Swift that runs on the device, applies
them and sends each tap or keystroke back to Roc by the node's path. The package also has a memo:
data Roc makes again only when its input moved.

The package knows no element or attribute name. Which tags mean what is a vocabulary's job:
[`packages/ui`](../ui/README.md) is one.

- `roc/`: the Roc package. `View` holds the nodes, events, the patch format, Roc's own diff and
  dispatch. `Memo` is the memo.
- `host/`: the host half. `ViewDiff.c` and `ViewDiff.h` (the diff in C), `ViewPatch.swift`
  (reads patches), `RocThread.swift` (the thread Roc runs on), `MemoSlot.swift` and
  `MemoChecks.swift` (the memo's host side).
- `runtime/Runtime.c`: the runtime symbols Roc calls, for an app that does not define its own.
- `scripts/ios-archive.sh <macOS archive> <iOS archive>`: makes a Roc archive linkable for iOS.
- `examples/memo`: the memo's example, on a platform of its own.
- `tests/memo`: the memo's tests, on a fixture app and platform, with the mistakes they catch.
- `tests/lists`: random lists made into one another, and how the work grows with a list.

Paths below are from the repository's root. The examples are on the generic platform,
[`platform/`](../../platform/README.md).

## Using it

1. **List the package in the app's header.** A platform cannot pass a package's module on to its
   app, so the app imports `view.View` itself:
<!-- snippet: platform/examples/counter/main.roc#header -->
```roc
app [program] { pf: platform "../../main.roc", view: "../../../packages/view/roc/main.roc" }
```
   A platform that uses the package lists it too:
<!-- snippet: platform/main.roc#packages -->
```roc
packages {
	view: "../packages/view/roc/main.roc",
}
```
2. **Generate the glue** with [`glue/SwiftGlue.roc`](../../glue/README.md) and put its
   `roc_swift_abi.h` on the include path. `ViewDiff.h` includes it by name, and the Swift files
   use the glue's `RocOwned`, `RocMemoInput` and `Memo.Moved`.
3. **Compile the C with clang, not `swiftc`.** `swiftc` drops the `-I` path when it hands a `.c`
   file to its link step. In Xcode, a header search path does it.
<!-- snippet: platform/tests/counter/run.sh#clang -->
```sh
clang -c -Wall -Wextra -Werror -I "$work" "$package/host/ViewDiff.c" -o "$work/ViewDiff.o"
```
4. **Give every view back to Roc.** A view's handlers are boxes only Roc can free, so the host
   frees a view, or anything holding one, by passing it to a provided function that takes it:
<!-- snippet: platform/main.roc#drop -->
```roc
## The model, when the app goes: the box moves in and Roc frees it on return; the body has
## nothing more to do.
drop_for_host : Held -> {}
drop_for_host = |_held| {}
```
<!-- snippet: platform/host/RocApp.swift#drop -->
```swift
/// The app goes: the boxes of effects still in flight (a prompt still up, a read still going)
/// are dropped, and the model. Their tasks are cancelled, and hold the app weakly, so their
/// answers go nowhere.
isolated deinit {
    for task in tasks.values { task.cancel() }
    for task in subscribed.values { task.cancel() }
    for drop in inFlight.values { drop() }
    let pointer = held.pointer
    roc.run { Roc.programDrop(pointer) }
}
```
5. **Define Roc's runtime symbols** with `runtime/Runtime.c` (or a file of the app's own): memory
   from the system allocator; a `dbg` and a failed `expect` reported on standard error, the app
   going on; a `crash` reported and the app stopped. Compile it with the glue on the include path,
   which checks each definition against the header:
<!-- snippet: packages/view/examples/memo/run.sh#runtime -->
```sh
clang -c -Wall -Wextra -Werror -I "$work" "$view/runtime/Runtime.c" -o "$work/Runtime.o"
```
6. **Call Roc on a `RocThread`** with the stack the app's deepest turn needs
   (`RocThread(stackSize:)`; in a debug build `view_stack_used`, called on it, says how much it has used). Every
   call goes through its `run`, one at a time. A debug build stops once a call has used more than half of it,
   saying how much, and says so if the stack runs out.
7. **Build for iOS through `scripts/ios-archive.sh`.** Roc targets only `arm64mac`
   (roc-lang/roc#13561), so build the app for macOS, then strip the archive's macOS stamp:
<!-- snippet: platform/examples/contacts/ios/build.sh#archive -->
```sh
"$roc" build --opt=dev --target=arm64mac --output="$work/mac.a" "$platform/examples/contacts/main.roc" > /dev/null
"$package/scripts/ios-archive.sh" "$work/mac.a" "$work/app.a" > /dev/null
```

## The memo

A screen declares its costly data once, as a top-level value: what it is made from (`select`)
and how (`made`, a pure function). `select` must pick a part the model holds, not build a new
value. The example is `packages/view/examples/memo`, a screen showing the sum of its numbers:
<!-- snippet: packages/view/examples/memo/app.roc#sum -->
```roc
## The sum of the screen's numbers: declared once, beside the view, as a top-level value.
sum : Memo(Screen.Model, List(U64), U64)
sum = Memo.of(|model| model.numbers, |numbers| List.sum(numbers))
```
A memo is the platform's: the glue gives its input a Swift type of its own, so the platform
names the app's types (the generic `platform/` has no memo). On each turn it keeps what was
made, or makes it again if the host found the input moved:
<!-- snippet: packages/view/examples/memo/platform.roc#turn -->
```roc
## A turn: the sum kept if the host found its input unmoved, else made, then the screen drawn.
turn_for_host : Held, Memo.Moved -> Turned
turn_for_host = |held, moved| {
	{ model, made: kept, checking } = Box.unbox(held)
	out = Memo.now(sum, kept, model, moved, checking)
	{
		held: Box.box({ model, made: Made(out), checking }),
		shown: view(model, out),
		turned: Memo.turned(kept, out, moved, checking),
	}
}
```
The host holds the input in a `MemoSlot`, which says whether the next input is the same memory:
<!-- snippet: packages/view/examples/memo/main.swift#turn -->
```swift
/// A turn: the memo's input asked for (twice in a debug build, which stops if the selector
/// builds a new value), the slot told it, and Roc's sum kept or made. What the screen shows.
func turn() -> (shown: String, turned: Memo.Turned) {
    let input = MemoChecks.selected(memo: "sum") { Roc.screenInputOwned(lending: held) }
    let step = Roc.screenTurn(held.pointer, slot.next(input))
    held = step.held
    #if DEBUG
        if step.turned == .wasted { MemoChecks.wasted(memo: "sum") }
    #endif
    return (step.shown, step.turned)
}
```

## Tests

- `mise run roc -- test packages/view/roc/main.roc`: the `expect`s in `View` and `Memo`.
- `mise run platform-test`: the generic platform's examples, which build this package's C diff
  and patch reader and check them against Roc's own bytes; the memo example; and the memo's tests
  (`packages/view/tests/memo`), with each mistake a platform could make written in its
  `mistakes/`, which must fail there. Also `packages/view/tests/lists`: Roc's diff and the C one agree on
  thousands of random lists, a row in both lists is never rebuilt, and four times the rows take about
  four times the work (counted in processor instructions, so a busy Mac doesn't matter).
- `mise run ios-archive-test`: `scripts/ios-archive.sh`.
