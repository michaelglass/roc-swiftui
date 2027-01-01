# Changelog

## Unreleased

- feat: `Controls` and `Modifiers`: SwiftUI's own controls and modifiers, some 250, generated from its list of names by
  rule and not one by one: `slider`, `date_picker`, `color_picker`, `picker`, `menu`, `grid`, `blur`, `tint`. An app is
  built with the Swift of those it uses, and of no other. A UI test sees their words, and works one by the
  `Modifiers.accessibility_identifier` it has.
- fix: the package compiles on Roc 0.1.0.
- feat: `UiTest.run_slowly`: a UI test in which answers are slow, of steps to `Do` and answers that
  `Arrive(First)` or `Arrive(Last)` between them.
- feat: `Draw.lazy(drawn, data)`: a part of the screen that is neither drawn nor compared until its data changes.
- feat: views over one that reaches the screen's edges (`Draw.layered`), and a box that blurs what is behind it
  (`backdrop: Frosted`).
- feat: a `Regular` pill fills its frame when its width is `Fill`, so pills share a row evenly.
- feat: a plan hears a finger held still on it, with or without a tap (`Draw.drawing_touched`); a UI test holds one with `HoldAt`.
- feat: the Swift that draws a view needs none of this repository's platform: `RocPane` takes the patches and
  `RocPaneView` shows them and says what was tapped, several in a window. The `ui` package carries it.
- feat: `RocPane.apply` also takes patches already read (`ViewPatch`), from a runtime that says its changes in
  another form.
- perf: taking out or putting in many rows takes work in step with the list's length, not with its square.
- test: the UI tests on a simulator wait up to 40 seconds for an element (was 10), for a busy Mac.

## 0.1.0

- feat: name what a builder takes: `Draw.VStackProps`, `Draw.ButtonProps` and the rest.
- feat: draw shapes on a plan in units of the app's own, and hear where it is tapped (`Draw.drawing`,
  `Draw.drawing_tapped`); a UI test taps one with `TapAt`.
- perf: a drawing of thousands of places is read in under half the time.
- feat: place a SwiftUI view of the app's own (`Draw.native`, `Draw.native_heard`; `RocScreen` takes
  the `NativeViews`).
- feat: draw on a Mac.
- feat: write UI tests in Roc (`UiTest`): run at once in `roc test`, or by real taps on a simulator
  (`uitest/RocUITests.swift`).
- feat: a scroll of any number of rows, of which only those about the screen are built
  (`Draw.long_list`); a part of the view named for the app's effects (`Draw.named`), which the host's
  `ScreenMoves`, given to `RocScreen`, focuses or scrolls to.
- feat!: the builders make a `View(msg)` (was `Tree.Node(msg)`). On the host, `RocTree` is `RocViews`
  and `TreeSlots` is `ViewSlots`.
- feat: generate the value types SwiftUI names (`Weight`, `TextStyle`, `BoxAlign`,
  `ButtonRole`, `Detent`: `Values`, and the host's enums with their `swiftUI`) from a committed
  snapshot of SwiftUI's list of names (`mise run ui-gen`; `ui-gen-refresh` re-reads Xcode's).
- feat: a weight or role left at `Default` sends no attribute; the host reads its absence as
  SwiftUI's `nil`.
- feat: generate three of SwiftUI's modifiers, `padding` (`Edges`), `lineLimit` (`LineLimit`,
  `LineBounds`) and `opacity` (`Opacity`, `Percent`), with their parsing on the host and a
  `View` method each; a box takes an `opacity`.
- feat: a text area's lines left at `Default` (was `Unlimited`) send no attribute, SwiftUI's
  `lineLimit(nil)`.
- feat!: generate `hstack` and `button` (`Elements`: props, attributes, builders, the host's
  parse and SwiftUI call) under SwiftUI's names: an hstack's `align` is `alignment`, sent as
  `alignment`; `FirstBaseline` is `FirstTextBaseline`, sent as `first-text-baseline`; a stack's
  `spacing: Standard` is `Default`, which sends no attribute.
- feat!: a button's tap is SwiftUI's `action` on the wire (was `click`): its event, the host's
  route and `Find.controls`' events all say `action`.
- feat!: generate the text area, `vstack`, `scroll`, `spacer`, `symbol` and a new `toggle`, and
  a text's `kerning`, under SwiftUI's names. The wire's renames, each old word to new, by
  element (an app that reads the wire sees them):
  - `ui-text-area`: the attribute `value` → `text`, and the event `input` → `text`;
  - `ui-vstack`, `ui-box` and `ui-row`: the attribute `align` → `alignment` (and each props
    field `align` → `alignment`);
  - `ui-symbol`: the attribute `name` → `system-name`;
  - `ui-text`: the attribute `tracking` → `kerning` (`Ui.Tracking` is `Ui.Kerning`).
- feat!: `Ui.TextAreaProps`, `Ui.VStackProps`, `Ui.SymbolProps` and `Ui.ScrollProps` are gone:
  each is now generated, and an app names it from `Draw` (`Draw.VStackProps`).
- feat: `Draw.toggle(title, is_on, props, made)`: a switch, sent as the attribute `is-on`, a flip
  as the event `is-on`. Roc must accept or change the value it is sent, or the control stays
  wrong.
- feat: `Draw.swipe(props, { left, right }, content)`: a card swiped away to one side. It follows
  the finger without a turn of Roc's, springs back from a short drag, lets the page scroll, and
  offers VoiceOver each side as an action. With `down: Leaves({ name, says })` in the handlers, a
  drag down takes the card too, from the top of any scroll it is in or holds.
- feat: draw a screen with `Draw`'s builders: stacks, boxes, scrolls, texts (tracked, days,
  clocks, `until`), symbols, spacers, buttons, rows, text areas, number fields, segmented
  choices, charts of lines and dots, a tab bar, navigation, `more`, sheets, alerts and slots.
- feat: give each element its props as Roc records and unions (`Ui`), each a choice the host
  draws, sent as the element's attributes.
- feat: make the numbers the host draws only through their parsers (`Percent`, `Kerning`,
  `HalfPoints`, `SquarePoints`, `LineBounds`), so a number the host cannot draw fails
  `roc check`.
- feat: take numbers in a field of a range and a unit of the app's own (`FieldRange`, `Bounded`,
  `Decimal`): the field sends its range, and the app hears only a number the range holds.
- feat: find a tree's controls, and an element by its test id, in tests (`Find`).
- feat: draw the tree on iOS with SwiftUI and Swift Charts (`RocTree`, `RocElement`,
  `RocScreen`), with the app's own slots (`TreeSlots`, `AppSlot`) and clock text
  (`ClockWords`); an attribute the host does not draw stops the app.
