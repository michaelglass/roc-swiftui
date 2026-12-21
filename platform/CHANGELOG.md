# Changelog

## Unreleased

- feat: run any app drawn as a tree on iOS by giving the platform `program`: `init`, `update`,
  `view` and `services`.
- feat: ask the host for effects from `init` and `update`, each naming the message its answer
  comes back as (`Effect`).
- feat: check, ask for and read the address book (`Effect.check_contacts`, `ask_contacts`,
  `read_contacts`), with permission only an answer gives (`AddressBook.Asker`,
  `AddressBook.Reader`), and limited access said apart from full (`AddressBook.Reach`).
- feat: open the app's page in the Settings app (`Effect.open_settings`).
- feat: declare the native services an app uses (`Service`); the host stops at launch, naming
  the key, when the app's `Info.plist` lacks the words iOS shows for one, and an effect of an
  undeclared service stops the app.
- feat: test an app's effects in Roc with `FakeHost.answered` and `FakeHost.settled`.
- feat: host the app in Swift with `TreeApp`, given every service (`Services`); tests hand fakes.
- feat: bridge the Swift host with `host/Bridging.h`.
- docs: three examples: a counter, a contacts list and a gallery of every `packages/ui` element.
