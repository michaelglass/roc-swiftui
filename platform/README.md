# platform

A Roc platform for any iOS app drawn as a tree ([`packages/tree`](../packages/tree/README.md)).
The app gives a model, its messages, a view and the native services it uses. The host draws each
tree, sends taps and keystrokes back, and does the effects the app asks for: for now the
address book and the app's page in Settings.

- `main.roc`: the platform. `Effect.roc` holds the effects, `Service.roc` the services,
  `AddressBook.roc` the address book's types, and `FakeHost.roc` a host for the app's own tests.
- `host/`: the Swift host. `TreeApp` starts the app, applies its patches and does its effects;
  each service is a protocol (`AddressBookService`, `SettingsService`) with a live one for iOS.
  `Bridging.h` is the Swift host's bridging header.
- `examples/`: `counter`, the smallest app; `contacts`, a list behind iOS's permission prompt;
  `gallery`, every element of [`packages/ui`](../packages/ui/README.md). The contacts and gallery
  examples' `ios/build.sh` builds each for the iOS simulator. The counter uses only
  `packages/tree`, which has no vocabulary of its own, so it writes its tags (`ui-text`,
  `ui-button`) by hand; an app with `packages/ui` builds them with `Draw`.
- `tests/`: each example driven by a Swift harness on the Mac.

Paths below are from the repository's root.

## Using it

1. **Give the platform `program`**: `init` and `update` return the next model and the effects to
   do; `view` draws the model; `services` lists the native services the app uses.
<!-- snippet: platform/examples/counter/main.roc#header -->
```roc
app [program] { pf: platform "../../main.roc", tree: "../../../packages/tree/roc/main.roc" }
```
<!-- snippet: platform/examples/counter/main.roc#program -->
```roc
Model : { count : I64, note : Str }

Msg : [Added, Taken, Noted(Str)]

program = { init, update, view, services }

## The counter uses no native service.
services : List(Service)
services = []

init : () -> (Model, List(Effect(Msg)))
init = || ({ count: 0, note: "" }, [])
```
2. **Declare every service the app uses.** At launch the host checks that the app's
   `Info.plist` holds the words iOS shows for each (`NSContactsUsageDescription` for the address
   book) and stops, naming the key, if not. An effect of an undeclared service stops the app.
<!-- snippet: platform/examples/contacts/main.roc#services -->
```roc
## The native services the list uses: the address book, and Settings once access is denied.
services : List(Service)
services = [AddressBook, Settings]
```
3. **Name the message each answer comes back as.** The host sends each answer back as a turn of
   its own:
<!-- snippet: platform/examples/contacts/main.roc#effects -->
```roc
init : () -> (Model, List(Effect(Msg)))
init = || (Checking, [Effect.check_contacts(|access| Checked(access))])

update : Model, Msg -> (Model, List(Effect(Msg)))
update = |model, msg|
	match msg {
		Checked(access) => accessed(access)
		Ask(asker) => (Asking, [Effect.ask_contacts(asker, |access| Answered(access))])
		Answered(access) => accessed(access)
		Read(Ok(read)) => (Listed(read), [])
		Read(Err(NotAllowed(withheld))) => refused(withheld)
		Read(Err(Failed(why))) => (Broken(why), [])
		OpenSettings => (model, [Effect.open_settings])
```
4. **Take permission only from an answer.** Only `NotAsked` holds the `Asker` that shows iOS's
   prompt, and only `Limited` and `Full` hold the `Reader` that reads. An app never makes one
   itself: `mise run leave-unforged` checks the examples for it.
5. **Test the app with `FakeHost`**, which answers each effect as the host would, until none is
   left. Name it only inside `expect`s:
<!-- snippet: platform/examples/contacts/main.roc#fake-host -->
```roc
# Granted: checked at launch, then read, listed whole.
expect FakeHost.settled(init(), program, { status: Full, fetched: Read({ reach: All, contacts: [ada] }) }) == Listed({ reach: All, contacts: [ada] })
```
6. **Define Roc's runtime symbols** (`roc_alloc`, `roc_realloc`, `roc_dealloc`, `roc_dbg`,
   `roc_expect_failed`, `roc_crashed`): compile `packages/tree/runtime/Runtime.c` with clang and the
   glue on its include path, or a file of the app's own, and use `host/Bridging.h` as the
   bridging header. A failed `expect` is reported and the app goes on; a `crash` stops it.
<!-- snippet: platform/examples/gallery/ios/build.sh#runtime -->
```sh
clang -c -target "$target" -isysroot "$sdk" -Wall -Wextra -Werror -I "$work" "$tree/runtime/Runtime.c" -o "$work/Runtime.o"
```
7. **Start the app on iOS with `TreeApp`**, handing it every service, the thread Roc runs on,
   the app's `Info.plist` and what draws each turn's patches (here into `packages/ui`'s
   `RocTree`):
<!-- snippet: platform/examples/gallery/ios/main.swift#start -->
```swift
_app = State(
    initialValue: TreeApp(
        services: Services(addressBook: LiveAddressBook(), settings: LiveSettings()),
        roc: RocThread(stackSize: 8 << 20),
        // A boundary: Bundle's Info.plist is a property list, there for every app bundle.
        info: Bundle.main.infoDictionary ?? [:], draw: screen.apply))
```

## Tests

- `mise run platform-test`: each example's Roc tests and its Swift harness (launch, each answer as
  a turn, taps and typing, and no leaks), an answer of the wrong kind or given twice refused by
  the compiler, and the contacts and gallery examples built for the iOS simulator.
- `mise run leave-unforged`: no example makes its own permission.
- `mise run platform-sim`: the contacts example on a new simulator with a live address book,
  access granted, revoked and never asked. Not part of `mise run check`.
