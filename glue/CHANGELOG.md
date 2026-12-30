# Changelog

## Unreleased

- feat: a hosted function may take boxes if it returns a record that hands each one back.
- fix: a tag union that holds itself through a record compiles when another type in it holds a box of the host's.

## 0.1.0

- feat: a Roc type named `View` is `RocView` in Swift, so it does not hide SwiftUI's `View`.
Vendored from roc-native-macos at `1b4142f`, which has hosted functions in Swift (`RocHosted`)
and `…Guarded` variants. Added:

- feat: call Roc with typed Swift values: numbers, `String`, records, tuples and tag unions
  (recursive ones too), `Try` as `Result`, lists, and `Dec` as `Decimal`.
- feat: read a large or long-lived result in place, without copying, through `…View` variants.
- feat: hand Roc's boxes to the host as types of their own (`Box(Held)` is `Held`), so a box of
  one kind cannot be passed where another is taken, and lend one for a call (`lending:`).
- feat: hold a Roc value and tell whether it moved without reading it (`RocOwned`,
  `RocMemoInput`, `sameMemory`, `cases()`).
- feat: refuse an unsupported shape or a name clash with a message naming it, never skipping
  it.
- docs: start every generated file with where it comes from and its licence: derived from
  roc-native-macos, Copyright © 2026 Luke Boswell, under the Universal Permissive License v1.0.
