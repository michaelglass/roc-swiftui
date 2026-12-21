# Changelog

## Unreleased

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
  `spacing: Standard` is `Default`, which sends no attribute. A button still sends `click`.
- feat: draw a screen with `Draw`'s builders: stacks, boxes, scrolls, texts (tracked, days,
  clocks, `until`), symbols, spacers, buttons, rows, text areas, number fields, segmented
  choices, charts of lines and dots, a tab bar, navigation, `more`, sheets, alerts and slots.
- feat: give each element its props as Roc records and unions (`Ui`), each a choice the host
  draws, sent as the element's attributes.
- feat: make the numbers the host draws only through their parsers (`Percent`, `Tracking`,
  `HalfPoints`, `SquarePoints`, `LineBounds`), so a number the host cannot draw fails
  `roc check`.
- feat: take numbers in a field of a range and a unit of the app's own (`FieldRange`, `Bounded`,
  `Decimal`): the field sends its range, and the app hears only a number the range holds.
- feat: find a tree's controls, and an element by its test id, in tests (`Find`).
- feat: draw the tree on iOS with SwiftUI and Swift Charts (`RocTree`, `RocElement`,
  `RocScreen`), with the app's own slots (`TreeSlots`, `AppSlot`) and clock text
  (`ClockWords`); an attribute the host does not draw stops the app.
