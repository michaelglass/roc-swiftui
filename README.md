# roc-swiftui

Build native iOS apps in [Roc](https://www.roc-lang.org), drawn by SwiftUI.

You write The Elm Architecture: a model, an `update` and a `view`, all plain functions. SwiftUI
draws real iOS controls, and your app's logic and tests stay in Roc.

[Example](#example) • [Getting started](#getting-started) • [Platform guide](platform/README.md) • [UI elements](packages/ui/README.md)

## Status

Early, and it changes often. It runs one real app so far, the workout tracker it was extracted
from. There are no releases yet, so you build from a clone.

**What works:**

- **UI:** stacks, text, buttons, fields, toggles, sheets, alerts, tabs, navigation, swipes and
  charts.
- **iOS services:** contacts, files, storage, notifications and today's date. An app can't read
  contacts or schedule a notification until iOS has said yes: the types don't allow it.
- **Testing:** test whole flows in Roc, with a fake iOS that gives the answers you choose.

**What doesn't yet:**

- An Xcode project template. Each app has its own build script for now.
- HTTP requests.
- Your own SwiftUI views, without changing this repo.

## Example

<!-- snippet: platform/examples/clicker/main.roc#app -->
```roc
app [program] {
	pf: platform "../../main.roc",
	tree: "../../../packages/tree/roc/main.roc",
	ui: "../../../packages/ui/roc/main.roc",
}

import pf.Effect
import tree.Tree
import ui.Draw

Model : { count : I64 }

Msg : [Increment, Decrement]

program = { init, update, view, services: [], opening: Closed, foreground: Ignored }

init : () -> (Model, List(Effect(Msg)))
init = || ({ count: 0 }, [])

update : Model, Msg -> (Model, List(Effect(Msg)))
update = |model, msg|
	match msg {
		Increment => ({ count: model.count + 1 }, [])
		Decrement => ({ count: model.count - 1 }, [])
	}

view : Model -> Tree.Node(Msg)
view = |model|
	Draw.vstack(
		{ spacing: Points(12) },
		[
			Draw.button("+", {}, Increment),
			Draw.text(model.count.to_str(), {}),
			Draw.button("-", {}, Decrement),
		],
	)
```

More in [`platform/examples`](platform/examples):

- [`gallery`](platform/examples/gallery/main.roc): every UI element.
- [`contacts`](platform/examples/contacts/main.roc): asks for permission, then lists your contacts.
- [`kept`](platform/examples/kept/main.roc): saves a count between launches.
- [`today`](platform/examples/today/main.roc): shows today's date.
- [`reminders`](platform/examples/reminders/main.roc): schedules notifications.

## Getting started

You need an Apple silicon Mac, Xcode, [mise](https://mise.jdx.dev) and the
[GitHub CLI](https://cli.github.com). Clone this repo, then:

1. Install the Roc version this repo uses: `mise run roc-bump`
2. Build the gallery: `platform/examples/gallery/ios/build.sh build/GalleryExample.app`
3. Start an iPhone simulator, then install it:
   `xcrun simctl install booted build/GalleryExample.app`

Open the gallery from the simulator's Home Screen. To write your own app, follow the
[platform guide](platform/README.md).

## How it works

1. `view` turns your model into a tree of plain data.
2. A diff compares it with the last tree and finds what changed.
3. A Swift host applies the changes, and SwiftUI draws them.
4. Each tap or keystroke goes back to `update` as a message.

The parts can be used separately:

- [`platform`](platform/README.md): the Roc platform, its Swift host and the iOS services.
- [`packages/ui`](packages/ui/README.md): the UI elements. Many are generated from SwiftUI's own
  API.
- [`packages/tree`](packages/tree/README.md): the tree and its diff.
- [`glue`](glue/README.md): generates typed Swift from a Roc platform.

## Contributing

Issues and ideas are welcome. `mise run check` formats, lints, type checks and tests everything.

## Licence

[UPL-1.0](LICENSE). Copyright © 2026 Michael Glass. `glue/SwiftGlue.roc` and `packages/ui`'s
`Ui.roc` start from Luke Boswell's
[roc-native-macos](https://github.com/lukewilliamboswell/roc-native-macos), also UPL-1.0
([`LICENSES/UPL-1.0.txt`](LICENSES/UPL-1.0.txt)).
