# Changelog

## Unreleased

- feat: a Mac app needs no Xcode: a release carries its Swift compiled, and `roc-swiftui run-mac` and `build-mac`
  have Roc link the app to it. An app with Swift of its own still needs Xcode. `OPT=speed` builds it
  without a debug build's checks.
- feat: `FakeHost.slowly` holds an app's answers back in a UI test until a step says each arrives, so a test
  can do things while the app waits.
- feat!: an app lists the websites it may send requests to: `program.websites` is `Only(["https://example.com"])`,
  `Only([])` for none, or `Anywhere`. A request to another is answered `NotListed` and never sent. A redirect to
  a website not listed is the answer, with its 3xx status, and one followed to another website takes none of the
  app's headers. `Http.Failure` has
  `NotListed(url)`, `HttpService.send` takes `redirects`, and `FakeHost.answered` takes the app's `program`.
- feat!: subscriptions worked out from the model: `program.subscriptions` lists what a model listens to, and the
  platform starts and stops each as the list changes. It takes the place of two things. For `foreground: Ignored`
  write `subscriptions: |_| []`, and for `foreground: Heard(msg)`, `subscriptions: |_| [Subscription.returning(msg)]`.
  The type is `Model -> List(Subscription(Msg))`: import `pf.Subscription` in place of `pf.Foreground`.
  For `Effect.latest(name, Job.listen(…))` put `Subscription.listen(…)` in the list for the models that
  listen, and drop the `Effect.stop`.
- feat: `Subscription.every(wait, msg)`: a clock, for as long as the model asks for it.
- feat!: a test makes things happen with `FakeHost.after(model, program, events, answers)`, of
  `FakeHost.returned`, `passed`, `said` and `ended`, in place of `FakeHost.speech` and `FakeHost.returned(program)`.
  `FakeHost.kept_going` says what a model listens to.
- feat: an app may draw a part of its view with `Draw.lazy`, so that a change beside a long list takes the same
  time however long the list is. A debug build checks that the part left alone is what it would have been.
- feat: a debug build stops, saying how much stack Roc used, once a turn or a background job has used more than
  half of its thread's. If the stack runs out, it says so before it crashes.
- feat: an app's own icon: `AppIcon` in its `Assets.xcassets` on the phone, `AppIcon.icns` on a Mac.

## 0.1.0

- feat: releases. An app names the platform, `ui` and `view` by address and needs no copy of this repository; the
  `roc-swiftui` command makes, checks, tests, builds, runs and upgrades it, with the Swift of the release it
  is on. The version is worked out from what changed: 0.X.Y, where a new X may break an app.
- feat!: an app is built with only the native services it uses, worked out from its effects. Remove `services`
  from `program`. An app that takes files opened into it says so with `FileImport.takes(…)` (was `Takes(…)`).
  `FakeHost.answered` no longer takes the `program`. A host of your own runs `scripts/services.sh` on the archive,
  which writes `Services.live()`; the live services are in `live/`. `Services` takes each service the app
  uses as `.made(…)`. `Effect` and `Job` are opaque, so an effect always has its own service.
- feat: bring a service of the app's own, in Swift (the host's `NativeService`). `Native.listening` and
  `Native.telling` name it and say how its text is read and written; `Job.listen` hears it and `Effect.tell` tells
  it things, both in the app's own types. `Services` takes a `native`, and `FakeHost.speech` answers for one. In a test,
  `FakeHost.did` says which named job an effect starts or stops, or what it tells a service.
- feat: run on a Mac: `scripts/app.sh build-mac` and `run-mac`.
- feat!: `view` returns a `View(msg)` (was `Tree.Node(msg)`). On the host, `TreeApp` is `RocApp`.
- feat: make and run an app from a `main.roc` and an `Info.plist` (`scripts/app.sh`), on the ready-made
  Swift app in `platform/ios`.
- feat!: move the screen from Roc: `Effect.focus`, `Effect.scroll_to` (parts named by `Draw.named`) and
  `Effect.hide_keyboard`. `RocApp` takes a `move`, which does them (`ScreenMoves` in packages/ui).
- feat: start a job that may be stopped or replaced (`Effect.start`, `latest`, `stop`): a wait
  (`Job.after`), a web request (`Job.fetch`, service `Http`), or long work away from the thread that
  updates and draws (`Job.in_background`), in steps that say how far it has got (`Job.in_steps`).
  `RocApp` takes the threads background work runs on (`RocWorkers`), by default up to four, and
  `Services` an `http` (`LiveHttp`, which keeps no cookies or cache).
- feat: run any app drawn as a tree on iOS by giving the platform `program`: `init`, `update`,
  `view`, `opening` and `foreground`.
- feat: ask the host for effects from `init` and `update`, each naming the message its answer
  comes back as (`Effect`).
- feat: check, ask for and read the address book (`Effect.check_contacts`, `ask_contacts`,
  `read_contacts`), with permission only an answer gives (`AddressBook.Asker`,
  `AddressBook.Reader`), and limited access said apart from full (`AddressBook.Reach`).
- feat: read each contact's birthday (`AddressBook.Birthday`: a real date, its `Dates.Month` and `Dates.Day`
  in range, its year `Known` or `Unknown`, Feb 29 with no year or in a leap year) and postal
  addresses (`AddressBook.PostalAddress`, every field iOS keeps, state included, as iOS gives
  them, with a typed `AddressBook.Label`: `Home`, `Work`, `School`, `Other`, `Custom` or
  `Unlabelled`). The host hands each contact over in iOS's words (`AddressBook.Card`), and the
  platform parses it once (`AddressBook.contact_of`); an impossible date reads as `Unreadable`,
  with iOS's own parts in an opaque `AddressBook.Unparsed` that only the parse makes. A `Fetched`
  read holds `cards`.
- feat: open the app's page in the Settings app (`Effect.open_settings`).
- feat: import a file the person picks (`Effect.import_file`, service `FileImport`): iOS's document
  picker, the Files app's places among them (an AirDropped file only once saved to Files); the
  answer is `FileImport.Outcome`, `Picked({ name, bytes })`, `Cancelled` or `Unreadable(why)`. The
  host reads the file inside its security-scoped access and gives the access up once it is read.
  No Info.plist key. A file over 50 MiB or a package reads as `Unreadable`, saying why, and a
  picker that cannot be shown answers `Unreadable` at once, and one that has not appeared within
  15 seconds answers `Unreadable("the picker did not appear")`; a picker up when the app goes is
  closed. `Services` takes a `fileImport` (`LiveFileImport`, shown over the foreground scene's
  frontmost view controller).
- feat: take a file opened into the app (AirDrop, which on an iPhone asks which app opens what it
  receives; the Share sheet; Files' "Open in"): `program.opening` is `Closed` or
  `Takes({ type, more, opened })` (one type or more), and each file comes back as the message
  `opened` makes, `FileImport.Opened`, `Received({ name, bytes })` or `Unreadable(why)`. The host
  stops at launch, naming each type, when the app's `Info.plist` `CFBundleDocumentTypes` differ
  from the types taken (ignoring case, and by conformance), or declare one by extension only; the
  host's app hands `TreeApp.open(url)` each URL iOS opens it with. Test it with
  `FakeHost.opened`.
- feat!: show notifications at set times, with no server (`Effect.check_notifications`,
  `ask_notifications`, `schedule_notifications`, service `Notifications`), with permission only an
  answer gives (`Notifications.Asker`, `Notifications.Scheduler`). Each set takes the place of the one
  before; the answer counts those that wait, those already past, and those beyond the 64 iOS holds.
  `Dates.Time` is a time of day. No Info.plist key. `Services` takes a `notifications`
  (`LiveNotifications`).
- feat: keep bytes under a name between launches (`Effect.save`, `Effect.load`, service `Storage`):
  a load answers `Storage.Loaded` (`NothingSaved`, `Loaded(bytes)` or `Unreadable(why)`), a save
  `Storage.Saved` (`Saved` or `Unsaved(why)`). A save is whole or not at all, and saves and loads are
  done in the order asked. `Services` takes a `storage` (`LiveStorage`, files in Application
  Support). Test it with `FakeHost`'s `Loaded` and `Saved` answers.
- feat: ask for today's date (`Effect.today`, service `Dates`): `Dates.Date`, a real Gregorian date
  in the phone's time zone. `Services` takes a `dates` (`LiveDates`). Test it with `FakeHost`'s
  `Date` answer.
- feat!: hear the person come back to the app: `program.foreground` is `Ignored` or `Heard(msg)`.
  The app's host hands `TreeApp.scene(phase)` each change of `scenePhase`. Test it with
  `FakeHost.returned`.
- feat: the host stops at launch, naming the key, when `Info.plist` lacks the words iOS shows for a service
  the app uses.
- feat: test an app's effects in Roc with `FakeHost.answered` and `FakeHost.settled`, given only
  the answers the app asks for (`FakeHost.Answer`: `Status`, `Fetched`, `Imported`); a question
  with no answer given stops the test, naming the kind.
- feat: host the app in Swift with `TreeApp`, given every service (`Services`; `Services.live()` is
  the phone's own); tests hand fakes. The host makes only the services the app uses.
- feat: bridge the Swift host with `host/Bridging.h`.
- test: drive the live document picker with an XCUITest, and open a vCard into the app, on a
  simulator made for the run (`mise run platform-picker-sim`, not in check).
- docs: three examples: a counter, a contacts list and a gallery of every `packages/ui` element.
