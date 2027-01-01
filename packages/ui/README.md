# ui

A native vocabulary for views drawn as plain data ([`packages/view`](../view/README.md)): the
elements a SwiftUI host draws (stacks, boxes, texts, buttons, fields, charts, sheets, a tab bar
and more), each element's props as a Roc record or union, and the attributes each sends. An
attribute is a name and a value, a plain string the host parses once into its own type.

- `roc/`: the Roc package. `Ui` holds the props, the attribute names (`AttrName`) and each
  element's attributes (`*_attrs`). `Draw` has a builder for each element. `Find` finds a view's
  controls, and an element by its test id.
- `host/`: the host half, in Swift. `RocViews.swift` mirrors the views drawn, one per slot, from
  the patches. `RocElement.swift` parses each element's attributes into Swift values.
  `RocScreen.swift`, `RocControls.swift` and `RocSwipe.swift` draw them with SwiftUI and Swift
  Charts; `Swipe.swift` says how far or fast a drag is a swipe.

The package knows no app: no palette, no screen, no slot, no unit. The example is the gallery,
`platform/examples/gallery` (paths below are from the repository's root): every element on three
tabs, with its Swift host in `ios/`.

`Ui.roc` is cut down from Luke Boswell's
[roc-native-macos](https://github.com/lukewilliamboswell/roc-native-macos) (`platform/Ui.roc` at
`1b4142f`), and `RocElement.swift` parses its attributes: Copyright © 2026 Luke Boswell,
Universal Permissive License v1.0 ([`LICENSES/UPL-1.0.txt`](../../LICENSES/UPL-1.0.txt)). What was
added for a phone is marked "Added:" in `Ui.roc`.

## Using it

1. **List `view` and `ui` in the app's header**, and import what it uses:
<!-- snippet: platform/examples/gallery/main.roc#header -->
```roc
app [program] { pf: platform "../../main.roc", ui: "../../../packages/ui/roc/main.roc", view: "../../../packages/view/roc/main.roc" }

import pf.Effect
import pf.FakeHost
import pf.FileImport
import pf.Subscription
import view.View
import ui.Controls
import ui.Draw
import ui.Find
import ui.Modifiers
import ui.Ui
```
2. **Build views only with `Draw`.** Roc has no package-private, so `View.element` and
   `View.hearing` stay public, but a view built by hand can send attributes the host does not
   draw.
   This repository checks its own app with `scripts/draw-only.sh`.
3. **Make each number the host draws with its `from_…`, once, as a top-level value.** `Percent`,
   `Tracking`, `HalfPoints`, `SquarePoints`, `LineBounds` and `FieldRange` refuse what the host
   cannot draw. A top-level value is worked out when Roc checks, so a bad one fails `roc check`:
<!-- snippet: platform/examples/gallery/main.roc#range -->
```roc
## The litres the field takes: none to ten, to two places.
litres : Ui.FieldRange([Litres])
litres = Ui.FieldRange.from_bounds({ min: 0, max: 10, places: 2 }) ?? crash "gallery: 0 is not above 10"
```
4. **Give a number field its range and its unit.** A field's number is a `Ui.Decimal(unit)`, and
   `Bounded.from_dec` makes one only if the range holds it, so one unit's number never meets
   another's range. The field sends its range to the host and reads back only a number:
<!-- snippet: platform/examples/gallery/main.roc#field -->
```roc
Draw.decimal_field(litres, model.litres, { placeholder: Placeholder("0.0"), design: RoundedMonospacedDigits, width: Fixed(80), test_id: TestId("litres") }, |drunk| Drank(drunk)),
```
5. **Find controls in tests as a UI test would**, by test id, and send them what the host sends:
<!-- snippet: platform/examples/gallery/main.roc#find -->
```roc
## `model` after the control known as `id` hears `event` with `payload`.
heard : Model, Str, Str, List(U8) -> Model
heard = |model, id, event, payload|
	match View.dispatch(view(model), Find.path_of(view(model), id), event, payload) {
		Msg(msg) => update(model, msg).0
		Ignored => crash "test: ${id} ignored ${event}"
	}
```
6. **Name the app's slots on the host.** The app declares an enum of its slots, conforming to
   `ViewSlots`, and names it `AppSlot`. It must have `top`, where the view at the top
   is drawn; each other slot is one `Draw.slot` names, and needs a platform that draws more than
   one view. A slot name the app does not have stops the app.
<!-- snippet: platform/examples/gallery/ios/GallerySlot.swift#slots -->
```swift
/// Where the gallery's views are drawn: its one view at the top, and the footer slot its Words page
/// holds (`Draw.slot("footer")`). This platform draws one view, so the footer stays empty; a
/// platform that draws more fills each slot `Draw.slot` names.
enum GallerySlot: String, Sendable, ViewSlots {
    /// The slot whose view is at the top.
    case top
    /// The slot the Words page holds.
    case footer
}

/// The slots the host half draws in: the gallery's.
typealias AppSlot = GallerySlot
```
7. **Say how a clock reads**, in an extension of `ClockWords`. The host half does not compile
   without it, clock or none:
<!-- snippet: packages/ui/ready/ReadyClock.swift#clock -->
```swift
/// How a clock reads: hours, minutes and seconds, as `1:02:03`.
extension ClockWords {
    /// `seconds` as hours, minutes and seconds.
    static func of(_ seconds: Int) -> String {
        let (hours, rest) = seconds.quotientAndRemainder(dividingBy: 3600)
        let (minutes, secs) = rest.quotientAndRemainder(dividingBy: 60)
        let padded = { (part: Int) in part < 10 ? "0\(part)" : "\(part)" }
        return "\(hours):\(padded(minutes)):\(padded(secs))"
    }
}
```
8. **Compile the host half into the app** with `packages/view/host`'s `ViewPatch.swift` and
   `RocThread.swift` (and its `ViewDiff.c` in a debug build, for `RocThread`'s check of its stack), for
   iOS 18 or later. The host half has no C of its own.
9. **Hand each turn's patches to a `RocPane`**, and show it with a `RocPaneView`, which says what the person
   did as `View.dispatch` takes it:
<!-- snippet: platform/ios/ReadyApp.swift#screen -->
```swift
RocPaneView(pane: screen, natives: NativeViews(view: natives.view)) { path, event, payload in
    app.event(path, event, payload)
}
```

## On a platform of your own

The Swift here draws for any Roc platform on iOS 18 or macOS 15. It does not care who keeps the state, or how: it takes
patches, as Roc's bytes or already read (`ViewPatch`), and gives back events. A window may hold several views. In this one
([`tests/embed`](tests/embed)) Swift keeps each card's name and count, and Roc only draws them:
<!-- snippet: packages/ui/tests/embed/platform.roc#embed-roc -->
```roc
## A card on the screen, as the host keeps it between turns.
Held : Box({ drawn : View.Drawn(Wish) })

Turn := { held : Held, patches : List(U8) }

start_for_host : Str, U64 -> Turn
start_for_host = |name, count| {
	drawn = View.Drawn.first(card({ name, count }))
	{
		held: Box.box({ drawn: drawn }),
		patches: drawn.mounted(),
	}
}

turn_for_host : Held, Str, U64 -> Turn
turn_for_host = |held, name, count| {
	{ drawn, patches } = Box.unbox(held).drawn.turn(card({ name, count }))
	{
		held: Box.box({ drawn: drawn }),
		patches,
	}
}

Heard := { held : Held, asked : [Nothing, For(Wish)] }

heard_for_host : Held, List(U16), Str, List(U8) -> Heard
heard_for_host = |held, path, event, payload|
	match Box.unbox(held).drawn.heard(path, event, payload) {
		Msg(wish) => { held, asked: For(wish) }
		Ignored => { held, asked: Nothing }
	}
```
<!-- snippet: packages/ui/tests/embed/Harness/main.swift#embed-swift -->
```swift
/// A card Roc draws, whose name and count are kept here.
@MainActor
final class Card: Identifiable {
    let pane = RocPane()
    private(set) var name: String
    private(set) var count: UInt64
    /// What Roc drew last, which only Roc can free.
    private var held: RocBox?

    init(name: String, count: UInt64) {
        self.name = name
        self.count = count
        show(Roc.cardStart(name, count))
    }

    /// The person did something: Roc says what they asked for, and what comes of it is decided here.
    func heard(_ path: [UInt16], _ event: String, _ payload: [UInt8]) {
        let heard = Roc.cardHeard(held, path, event, payload)
        held = heard.held.pointer
        switch heard.asked {
        case .nothing: return
        case .for(.add): count += 1
        case .for(.rename(let words)): name = words
        }
        show(Roc.cardTurn(held, name, count))
    }

    private func show(_ turn: Turn) {
        held = turn.held.pointer
        pane.apply(turn.patches)
    }

    isolated deinit { Roc.cardDrop(held) }
}

/// A window of SwiftUI's own, with Roc's cards in it.
struct Cards: View {
    let cards: [Card]

    var body: some View {
        HStack(alignment: .top) {
            ForEach(cards) { card in RocPaneView(pane: card.pane, heard: card.heard) }
        }
    }
}
```
- **Compile** `packages/ui/host`, `packages/ui/ready`, `packages/ui/controls` and
  `packages/view/host/ViewPatch.swift` with the glue (`glue/SwiftGlue.roc`). A release's `ui` package has them all at
  those paths. To compile only the controls your app uses, give `scripts/controls.sh` Roc's archive and a folder, and
  compile that folder in place of `packages/ui/controls`.
- **Lazy parts** (`Draw.lazy`) are drawn every turn with `View.Drawn.turn`. To leave them as they are, compare their
  memory, with `View.Drawn.turn!` and `LazyParts.swift`.
- **Everything else is the platform's own**: `Effect`, the services and `RocApp` are not needed, and not there.

## Leaving a part as it is

An app draws its whole screen on every turn, and the change is found by comparing. If one part is large and
something beside it changes often, draw that part with `Draw.lazy`:
<!-- snippet: platform/examples/shopping/phone/main.roc#lazy -->
```roc
# Typing leaves the list as it is.
Draw.lazy(items_list, model.items),
```
It is drawn again only once `model.items` has moved in memory. Until then it is neither drawn nor compared,
however long it is. (Joy's `Html.lazy` works this way.)

- Give it what the model holds. A value made in `view`, such as a filtered list, is in new memory every turn, so the
  part is always drawn: correct, but nothing is saved.
- Give it a named function, not a lambda that uses other parts of the model.
- A debug build draws the part all the same, and stops if it isn't what it was.

## A drawing, and a view of your own

`Draw.drawing` draws areas, paths, squares, dots and words on a plan in units of your own; with
`Draw.drawing_tapped` a tap says where on the plan it fell. `Draw.drawing_touched` takes a tap and a finger
held still, each `Heard` or `Ignored`: `{ tap: Ignored, hold: Heard(|spot| Pinned(spot)) }`. A UI test taps one with `TapAt` and holds one with `HoldAt`:
<!-- snippet: platform/examples/own/main.roc#drawing -->
```roc
# A lake 400 metres across: its shore, two buoys, and where the boat has been. A tap sends it.
Draw.drawing_tapped(
	{ across: metres(400), down: metres(300), test_id: TestId("lake") },
	[
		Area({ corners: [{ x: 20, y: 150 }, { x: 150, y: 20 }, { x: 380, y: 60 }, { x: 330, y: 280 }, { x: 90, y: 270 }], fill: pale }),
		Squares({ centres: [{ x: 150, y: 90 }, { x: 250, y: 200 }], side: metres(12), fill: Label }),
		Path({ through: been, ends: Open, color: blue, width: wake, look: Dashed }),
		Dots({ centres: been.take_last(1), radius: hull, fill: blue }),
		Words("Lake", { at: { x: 200, y: 150 }, style: Footnote, weight: Semibold, color: Label }),
	],
	|place| Sent(place),
),
```
`Draw.native` places a SwiftUI view of your own, which the host hands to `RocScreen` in its
`NativeViews`:
<!-- snippet: platform/examples/own/main.roc#own-view -->
```roc
Draw.native({ name: "dial", words: been.len().to_str(), height: Fixed(80) }),
```

## A card swiped away

`Draw.swipe` holds a card the person swipes to one side. SwiftUI moves it with the finger, so no
frame waits for Roc; Roc hears one message, `left` or `right`, once a swipe has taken the card off
the screen (a third of its width, or a flick), and what it draws next stands in the card's place.
Less than that springs back, unheard. A drag up or down scrolls the page. The names are what
VoiceOver offers in place of the swipe; give everyone else a way without one too, such as buttons:
<!-- snippet: platform/examples/gallery/main.roc#swipe -->
```roc
# Swiped right, a glass is poured; swiped left, the day starts again.
Draw.swipe(
	{ left: "Start again", right: "Pour", test_id: TestId("glass") },
	{ left: Cleared, right: Poured },
	Draw.box({ fill: pale, radius: Points(12), padding: All(24), width: Fill }, Draw.text(of_goal(drunk), {})),
),
```

Down is a way off too when the handlers say `down: Leaves({ name, says })`. A scroll the card is in
or holds keeps the drag unless it was at its top when the finger came down.

## Generated from SwiftUI

Four files are generated, not written by hand, and are not edited: `roc/Values.roc` (the value
types SwiftUI names, and the number types made by rule), `roc/Elements.roc` (the props,
attributes and builders of the generated elements), `host/RocGenerated.swift` (their parsing,
Foundation only) and `host/RocGeneratedSwiftUI.swift` (each one's SwiftUI value or call). They
come from SwiftUI's own list of names, its symbol graph for the iOS simulator as Xcode writes it,
kept trimmed in `gen/graph/`, by `gen/UiGen.roc`, which `mise run ui-gen` runs.
`mise run ui-gen-check` (in check) fails if they are stale, and `mise run ui-gen-refresh` reads
Xcode's whole list again.

**Every control and modifier by rule.** `roc/Controls.roc` has a builder for each SwiftUI view whose
parameters the rules in `gen/Derive.roc` can carry (a slider, a date picker, a colour picker, a
grid), and `roc/Modifiers.roc` one for each modifier (`blur`, `tint`, `control_size`), each under
SwiftUI's name. A modifier takes the view it is of first. Each has one builder, for the fullest of
SwiftUI's ways to make it; what SwiftUI also does without, an app may leave out. Nothing lists them by
hand; `gen/skipped.txt` says what is not generated, and why. Each one's Swift is a file of its own in
`controls/`, and an app's build compiles only those its Roc uses (`scripts/controls.sh`).
`tests/every/run.sh <simulator>` draws every one of them on an iPhone simulator.

In a UI test a generated control is known by the `Modifiers.accessibility_identifier` it has.

What is generated with choices of ours, from `gen/Spec.roc`:
- **Elements:** `hstack`, `vstack`, `scroll`, `spacer`, `symbol`, `button`, `text_area` and
  `toggle`, each with its props, attributes, builder, the host's parse and SwiftUI's call.
- **Modifiers:** `padding`, `lineLimit`, `opacity`, and a text's `kerning`.
- **Values:** `Weight`, `TextStyle`, `BoxAlign`, `ButtonRole`, `Detent` and `VerticalAlign`.

The text, the segmented control, the sheet and the alert stay hand-written, as do the box, the
row and every element only a phone has.

An element, modifier or value is added in `gen/Spec.roc`, under SwiftUI's own names. The
generator refuses one that SwiftUI lacks, adds after iOS 18 or has deprecated. What SwiftUI's
list cannot say is a rule: a range (opacity as a whole percent from 1 to 99), what "not set"
means (the tag `Default`, which sends nothing), a closure (a message), or a field of our own. A
box takes the generated `opacity`:
<!-- snippet: platform/examples/gallery/main.roc#opacity -->
```roc
# Half of the box shows over what is behind it.
Draw.box(
	{ fill: pale, border: Line({ color: blue, width: hairline }), radius: Points(12), spoken: Spoken("A box read as one sentence"), test_id: TestId("card"), opacity: Translucent(half) },
	Draw.text("A long line that shrinks to fit rather than wrap onto the next", { overflow: Shrink(half) }),
),
```

A control SwiftUI binds (`Toggle(_:isOn:)`, `TextField`'s `text`) is a binding in Roc: the value
it shows and a message made of a new one, both under SwiftUI's label (the attribute `is-on`
holds the value, and the event `is-on` carries a change). The host sends each change once, and
shows what the person set until Roc's next value. So Roc must accept or change the value it is
sent: a screen that refuses or filters a change never changes its value, and the control stays
wrong. The gallery's toggle keeps the flip it hears:
<!-- snippet: platform/examples/gallery/main.roc#toggle -->
```roc
Draw.toggle("Remind me", model.reminded, { test_id: TestId("remind") }, |on| Reminded(on)),
```

## Tests

- `mise run roc -- test packages/ui/roc/main.roc`: the attributes each element's props send, and
  `Find` on a sample view.
- `mise run platform-test`: the gallery's own tests; then its view read by `RocViews` and
  `RocElement` on the Mac (an attribute the host does not draw fails it), driven by route; then
  the gallery built for the iOS simulator.
- `mise run ui-gen-check`: the generated files are what the spec and the trimmed list make; the
  generator's own tests run in `mise run roc-test`.
