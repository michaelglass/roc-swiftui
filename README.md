# roc-swiftui

Native iOS apps written in Roc, drawn by SwiftUI. Roc builds each screen as a tree of plain data
from the app's model; a diff turns two trees into patches; a Swift host applies them and sends
each tap and keystroke back to Roc. The app's effects (the address book, its page in Settings)
are typed values, and a permission is a value only the host's answer can give.

It was extracted from an iOS app, its first user, and is early: the API moves with each Roc
nightly.

## Parts

- [`packages/tree`](packages/tree/README.md): the tree, its diff (in Roc and in C), the patch
  format, the memo, and the runtime and archive script an iOS build needs.
- [`packages/ui`](packages/ui/README.md): a vocabulary for the tree, the elements SwiftUI
  draws, with a builder for each (`Draw`) and the Swift that draws them. Most of it is generated
  from SwiftUI's symbol graph by [`packages/ui/gen`](packages/ui/gen).
- [`platform`](platform/README.md): a Roc platform for any iOS app drawn as a tree, with its
  Swift host and six examples (`counter`, `contacts`, `gallery`, `kept`,
  `today`, `reminders`).
- [`glue`](glue/README.md): a `roc glue` script that gives a Swift host typed values.

## Quick start

On an Apple silicon Mac with Xcode, [mise](https://mise.jdx.dev) and `gh`:

1. `mise run roc-bump` installs the Roc nightly pinned in `roc/NIGHTLY`.
2. `mise run check` formats, lints, type checks and tests everything, and builds the contacts
   and gallery examples for the iOS simulator.
3. `platform/examples/gallery/ios/build.sh build/GalleryExample.app` builds the gallery alone;
   install it with `xcrun simctl install booted build/GalleryExample.app`.

The smallest app is [`platform/examples/counter/main.roc`](platform/examples/counter/main.roc);
the platform's README walks through it.

## Licence

[UPL-1.0](LICENSE). Copyright © 2026 Michael Glass. `glue/SwiftGlue.roc` and `packages/ui`'s
`Ui.roc` start from Luke Boswell's
[roc-native-macos](https://github.com/lukewilliamboswell/roc-native-macos), also UPL-1.0
([`LICENSES/UPL-1.0.txt`](LICENSES/UPL-1.0.txt)).
