# roc-swiftui

Build native iOS and Mac apps in [Roc](https://www.roc-lang.org), drawn by SwiftUI.

It uses The Elm Architecture: you write a model, an `update` and a `view`, and SwiftUI draws real
iOS (or Mac) controls. Your app's logic and tests stay in Roc.

[Example](#example) • [Getting started](#getting-started) • [Platform guide](platform/README.md) • [UI elements](packages/ui/README.md)

**Building for the Mac?** The same app runs there too (`roc-swiftui run-mac`), newly and little
tried. Luke Boswell's [roc-native-macos](https://github.com/lukewilliamboswell/roc-native-macos) is
made for the Mac.

## Status

basically alpha. this is all AI slop. use at your own risk :p 

**What works:**

- **UI:** stacks, text, buttons, fields, toggles, sheets, alerts, tabs, navigation, swipes,
  charts and lists of any length.
- **iOS services:** web requests, contacts, files, storage, notifications and today's date. An app can't read
  contacts or schedule a notification until iOS has said yes: the types don't allow it.
- **Only the websites you list:** a request to any other never leaves the phone.
- **Small builds:** an app is built with only the iOS services it uses, worked out from its code.
- **Jobs:** timers, web requests and long work in the background, which you can replace or stop.
- **Subscriptions:** a clock, a service of your own or the person coming back, listened to only while your model
  says so.
- **Testing:** test whole flows in Roc, with a fake iOS that gives the answers you choose. The same
  UI test can also run on a simulator, with real taps.

- **Your own Swift:** a service (a sensor, a connection) your Roc listens to and tells things, and a
  SwiftUI view it places, in files beside your `main.roc`
  ([guide](platform/README.md#a-service-or-a-view-of-your-own)).
- **Drawings:** shapes on a plan of your own, such as a floor plan, that hear where they are tapped.

## Example

<!-- snippet: platform/examples/clicker/main.roc#app -->
```roc
app [program] {
	pf: platform "../../main.roc",
	ui: "../../../packages/ui/roc/main.roc",
	view: "../../../packages/view/roc/main.roc",
}

import pf.Effect
import view.View
import ui.Draw

Model : { count : I64 }

Msg : [Increment, Decrement]

program = { init, update, view, opening: Closed, subscriptions: |_| [], websites: Only([]) }

init : () -> (Model, List(Effect(Msg)))
init = || ({ count: 0 }, [])

update : Model, Msg -> (Model, List(Effect(Msg)))
update = |model, msg|
	match msg {
		Increment => ({ count: model.count + 1 }, [])
		Decrement => ({ count: model.count - 1 }, [])
	}

view : Model -> View(Msg)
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
- [`stopwatch`](platform/examples/stopwatch/main.roc): a clock that goes only while it runs.
- [`reminders`](platform/examples/reminders/main.roc): schedules notifications.
- [`primes`](platform/examples/primes/main.roc): counts primes in the background.
- [`search`](platform/examples/search/main.roc): searches the web as you type.
- [`shopping`](platform/examples/shopping): an app and its server, both in Roc, sharing the code for what they send
  each other.

## Getting started

You need an Apple silicon Mac, and Xcode for iPhone apps. A Mac app needs only the first two steps, then
`roc-swiftui run-mac my-app`.

1. Download [`roc-swiftui`](https://github.com/michaelglass/roc-swiftui/releases/latest/download/roc-swiftui),
   make it runnable (`chmod +x roc-swiftui`) and put it on your path.
2. Make an app: `roc-swiftui new my-app "My App"`
3. Open it in a simulator: `roc-swiftui run my-app`

Your app is `main.roc` and an `Info.plist`. `main.roc` names the release it is on, and Roc and everything else
it needs is fetched for you. `roc-swiftui test my-app` runs its tests.

To put it on your iPhone, `roc-swiftui project my-app` makes an Xcode project (this needs
[XcodeGen](https://github.com/yonaskolb/XcodeGen)). The [platform guide](platform/README.md) covers the
rest.

**Moving to a new release:** get the new `roc-swiftui`, then `roc-swiftui upgrade my-app`. Versions are 0.X.Y: a
new X may need changes to your app, a new Y does not. Nobody picks the number: it is worked out from what changed. The
[release notes](https://github.com/michaelglass/roc-swiftui/releases) say which.

## How it works

roc-swiftui uses [The Elm Architecture](https://guide.elm-lang.org/architecture/). A tap or
keystroke becomes a message, `update` returns the new model, and `view` says what the screen
should look like. SwiftUI is then told only what changed.

The parts can be used separately:

- [`platform`](platform/README.md): the Roc platform, its Swift host and the iOS services.
- [`packages/ui`](packages/ui/README.md): the UI elements. Many are generated from SwiftUI's own
  API.
- [`packages/view`](packages/view/README.md): finds what changed between two views.
- [`glue`](glue/README.md): generates typed Swift from a Roc platform.

## Contributing

Issues and ideas are welcome. Clone this repo, install [mise](https://mise.jdx.dev), then `mise run roc-bump`
installs the Roc it uses and `mise run check` formats, lints, type checks and tests everything.
`scripts/app.sh` is `roc-swiftui` for an app on your clone. `scripts/release.sh` makes a release.

## Thanks

To [Luke Boswell](https://github.com/lukewilliamboswell), whose
[roc-native-macos](https://github.com/lukewilliamboswell/roc-native-macos) and
[roc-signals](https://github.com/lukewilliamboswell/roc-signals) this grew out of. Our UI
vocabulary and Swift glue both started from Luke's code.

To [Joy](https://github.com/niclas-ahden/joy), which showed that The Elm Architecture can be fast in
Roc.

## Licence

[UPL-1.0](LICENSE). Copyright © 2026 Michael Glass. `glue/SwiftGlue.roc` and `packages/ui`'s
`Ui.roc` start from Luke Boswell's
[roc-native-macos](https://github.com/lukewilliamboswell/roc-native-macos), also UPL-1.0
([`LICENSES/UPL-1.0.txt`](LICENSES/UPL-1.0.txt)).
