# platform

A Roc platform for iOS (and Mac) apps that use The Elm Architecture. The app gives a model, its messages, an
`update` and a `view` ([`packages/view`](../packages/view/README.md)). The host draws each view, sends
taps and keystrokes back, and does the effects the app asks for: for
now the address book (with each contact's birthday and postal addresses), the app's page in Settings,
a file the person picks, what the app keeps between launches, today's date, and notifications. It also waits, sends web requests, and runs long work in the background.

- `main.roc`: the platform. `Effect.roc` holds the effects, `Service.roc` the services,
  `AddressBook.roc` the address book's types, `FileImport.roc` a picked file's,
  `Storage.roc` a load's and a save's, `Http.roc` a request's, `Job.roc` what may be stopped, `Dates.roc` a date, `Notifications.roc` a notification, and `FakeHost.roc` a host for the app's own tests.
- `host/`: the Swift host. `RocApp` starts the app, applies its patches and does its effects;
  `RocWorkers` runs background work;
  each service is a protocol (`AddressBookService`, `SettingsService`, `FileImportService`,
  `StorageService`, `DatesService`, `NotificationsService`, `HttpService`) with a live one for iOS and
  the Mac (`live/`), built only into apps that use it; `NativeService` is one the app brings itself. `Bridging.h` is
  the Swift host's bridging header.
- `examples/`: `counter`, the smallest app; `own`, a service and a view of the app's own; `clicker`, the same drawn with `packages/ui` (the repository's README shows it); `contacts`, a list behind iOS's permission prompt,
  with birthdays and addresses, and a file imported; `kept`, a count kept between launches; `today`, the date, asked again on each return; `stopwatch`, a clock that goes only while it runs; `primes`, long work in the background; `search`, a web search as the person types; `shopping`, an app and its server, in Roc on [basic-webserver](https://github.com/roc-lang/basic-webserver), sharing a package; `reminders`, notifications on set days; `gallery`, every element of
  [`packages/ui`](../packages/ui/README.md). The contacts and gallery examples' `ios/build.sh`
  builds each for the iOS simulator. The counter uses only `packages/view`, which has no
  vocabulary of its own, so it writes its tags (`ui-text`, `ui-button`) by hand; an app with
  `packages/ui` builds them with `Draw`.
- `tests/`: each example driven by a Swift harness on the Mac.

Paths below are from the repository's root.

## Using it

1. **Give the platform `program`**: `init` and `update` return the next model and the effects to
   do; `view` draws the model; `opening` says which files the app takes when one is opened into it
   (`Closed`: none); `subscriptions` says what a model listens to
   ([below](#listening-while-the-model-says-so)); `websites`, which ones it may send requests to.
<!-- snippet: platform/examples/counter/main.roc#header -->
```roc
app [program] { pf: platform "../../main.roc", view: "../../../packages/view/roc/main.roc" }
```
<!-- snippet: platform/examples/counter/main.roc#program -->
```roc
Model : { count : I64, note : Str }

Msg : [Added, Taken, Noted(Str)]

program = { init, update, view, opening, subscriptions, websites: Only([]) }

## The counter takes no file opened into it.
opening : FileImport.Opening(Msg)
opening = Closed

## The app listens to nothing.
subscriptions : Model -> List(Subscription(Msg))
subscriptions = |_| []

init : () -> (Model, List(Effect(Msg)))
init = || ({ count: 0, note: "" }, [])
```
2. **Give `Info.plist` the words iOS shows** when the app asks the person: `NSContactsUsageDescription`,
   if it uses the contacts. At launch the host stops, naming the key, if one is missing. No other service
   needs one. There is no list of services to keep: an app is built with the ones its effects need, and with
   no Swift or framework of the others.
3. **Name the message each answer comes back as.** The host sends each answer back as a turn of
   its own:
<!-- snippet: platform/examples/contacts/main.roc#effects -->
```roc
init : () -> (Model, List(Effect(Msg)))
init = || ({ book: Checking, file: NotImported }, [Effect.check_contacts(|access| Checked(access))])

update : Model, Msg -> (Model, List(Effect(Msg)))
update = |model, msg|
	match msg {
		Checked(access) => accessed(model, access)
		Ask(asker) => ({ ..model, book: Asking }, [Effect.ask_contacts(asker, |access| Answered(access))])
		Answered(access) => accessed(model, access)
		Read(Ok(read)) => ({ ..model, book: Listed(read) }, [])
		Read(Err(NotAllowed(withheld))) => refused(model, withheld)
		Read(Err(Failed(why))) => ({ ..model, book: Broken(why) }, [])
		OpenSettings => (model, [Effect.open_settings])
		ImportFile => ({ ..model, file: Picking }, [Effect.import_file(|outcome| Imported(outcome))])
		Imported(outcome) => ({ ..model, file: Imported(outcome) }, [])
		Opened(file) => ({ ..model, file: Opened(file) }, [])
```
4. **Take permission only from an answer.** Only `NotAsked` holds the `Asker` that shows iOS's
   prompt, and only `Limited` and `Full` hold the `Reader` that reads. An app never makes one
   itself: `mise run leave-unforged` checks the examples for it. A file needs no permission:
   `Effect.import_file` shows iOS's document picker (the Files app's places; an AirDropped file
   only once saved to Files), and the answer is `Picked({ name, bytes })`, `Cancelled` or
   `Unreadable(why)`. The host reads the file inside its security-scoped access and gives the
   access up once it is read. A file over 50 MiB, or a package (a `.pages` document is a folder),
   is `Unreadable`, saying why; so is a picker with no screen free to show over, or one that has not
   appeared 15 seconds after it was asked for. A picker still up when the app goes is closed.
5. **Take files opened into the app**, unasked: from AirDrop (on an iPhone, AirDrop asks which
   app opens what it receives), the Share sheet, or Files' "Open in". `opening` names the types
   (UTIs) the app takes, one or more (`type`, then `more`), and the message each file comes back
   as, `Received({ name, bytes })` or `Unreadable(why)`, read as a picked file is. The app's
   `Info.plist` must declare exactly these types in `CFBundleDocumentTypes`: the host checks at
   launch (ignoring case, and by conformance: an app taking `public.text` takes a declared
   `public.vcard`), and stops naming each type that differs, or an entry declared by extension
   only. The host's app hands
   `RocApp.open(url)` each URL iOS opens it with (SwiftUI's `onOpenURL`, or a scene delegate's URL
   contexts).
<!-- snippet: platform/examples/contacts/main.roc#opening -->
```roc
## The files the list takes when one is opened into it: vCards. Its Info.plist declares the same
## type, which the host checks at launch.
opening : FileImport.Opening(Msg)
opening = FileImport.takes({ type: "public.vcard", more: [], opened: |file| Opened(file) })
```
6. **Read what the host read, parsed.** The host hands each contact over in iOS's words (an
   `AddressBook.Card`), and the platform makes the app's `Contact` from it once. A birthday is
   `NoBirthday`, a `Birthday` that is a real date, or `Unreadable` with iOS's own parts (an
   opaque `Unparsed`, read with `parts()`, so its parts never make a real date). A
   `Birthday`'s `Month` and `Day` cannot be out of range, its year is `Known` or `Unknown` (iOS
   keeps a birthday as a month and day alone), and Feb 29 is one only with no year or in a leap
   year. A date iOS holds that does not exist (Feb 30, year 0, a part left out) is `Unreadable`, so
   an app can tell a broken birthday from none. A postal address's fields are iOS's strings as given, whether the address is
   complete or not: iOS keeps a field never filled in as the empty string, so an empty one is not
   told apart from an absent one. They include the state, sub-locality and sub-administrative
   area, which some countries' addresses need. Its label is typed for iOS's own (`Home`, `Work`,
   `School`, `Other`, the same in every language), `Custom` for one the person wrote, or
   `Unlabelled`.
<!-- snippet: platform/examples/contacts/main.roc#birthday -->
```roc
## A birthday as the list shows it: "born 29 February", and its year when known.
born_on : AddressBook.Birthday -> Str
born_on = |birthday| {
	day_month = "${birthday.day().to_u8().to_str()} ${month_name(birthday.month())}"
	match birthday.year() {
		Known(year) => "born ${day_month} ${year.to_str()}"
		Unknown => "born ${day_month}"
	}
}
```
7. **Keep what must survive a relaunch** with `Effect.save`, bytes under a name, and read it back
   with `Effect.load`. A load answers `NothingSaved`, `Loaded(bytes)` or `Unreadable(why)`; a save,
   `Saved` or `Unsaved(why)`, which leaves what was there. Do not save over an `Unreadable`: it may
   yet be read another time. The host does them one at a time in the order asked, so a save after
   each tap ends with the newest. They are files in the app's Application Support, which iOS backs
   up, and deletes with the app:
<!-- snippet: platform/examples/kept/main.roc#storage -->
```roc
init : () -> (Model, List(Effect(Msg)))
init = || (Loading, [Effect.load("count", |loaded| Loaded(loaded))])

update : Model, Msg -> (Model, List(Effect(Msg)))
update = |model, msg|
	match (model, msg) {
		(_, Loaded(NothingSaved)) => (Counting({ count: 0, kept: Kept }), [])
		(_, Loaded(Loaded(bytes))) => (counted(bytes), [])
		(_, Loaded(Unreadable(why))) => (Unreadable(why), [])
		(Counting({ count, .. }), Added) => {
			next = count + 1
			(Counting({ count: next, kept: Keeping }), [Effect.save({ name: "count", bytes: next.to_str().to_utf8() }, |saved| Saved({ count: next, saved }))])
		}
		(Counting({ count, .. }), Saved({ count: asked, saved })) if asked == count => (Counting({ count, kept: kept_of(saved) }), [])
		_ => (model, [])
	}
```
8. **Ask for today's date** with `Effect.today`: a real Gregorian date in the phone's time zone, its
   month and day (`Dates.Month`, `Dates.Day`) a birthday's too, so the two compare. It is only true until midnight, so ask
   again when the person comes back: `Subscription.returning` names the message for that, which a launch, or
   Control Centre pulled over the app, does not send:
<!-- snippet: platform/examples/today/main.roc#today -->
```roc
## The date may have changed while the person was away.
subscriptions : Model -> List(Subscription(Msg))
subscriptions = |_| [Subscription.returning(Returned)]

init : () -> (Model, List(Effect(Msg)))
init = || (Asking, [Effect.today(|date| Told(date))])

update : Model, Msg -> (Model, List(Effect(Msg)))
update = |model, msg|
	match msg {
		Returned => (model, [Effect.today(|date| Told(date))])
		Told(date) => (Today(date), [])
	}
```
   The app's host tells `RocApp` each change of SwiftUI's `scenePhase`; without this line the app
   never hears a return:
<!-- snippet: platform/ios/ReadyApp.swift#phase -->
```swift
.onChange(of: phase) { app.scene(phase) }
```
9. **Show notifications at set times** with `Effect.schedule_notifications`: the whole set, each a
   `title`, a `body`, a `date` and a `Dates.Time`, in place of the set before (an empty one takes them
   away). As with the contacts, only `NotAsked` holds the `Asker` for iOS's prompt and only `Allowed`
   the `Scheduler`; ask when the person wants a reminder, not at launch. The answer says how many
   wait, how many had already passed, and how many are beyond the 64 iOS holds (the latest ones), so
   schedule again each time the app is opened. One shows while the app is open too. A tap on one
   opens the app, and tells it nothing more:
<!-- snippet: platform/examples/reminders/main.roc#reminders -->
```roc
## The person may have turned notifications on or off while away.
subscriptions : Model -> List(Subscription(Msg))
subscriptions = |_| [Subscription.returning(Returned)]

init : () -> (Model, List(Effect(Msg)))
init = || ({ cards: [ada, ben], reminders: Checking }, [Effect.check_notifications(|access| Answered(access))])

update : Model, Msg -> (Model, List(Effect(Msg)))
update = |model, msg|
	match msg {
		Returned => (model, [Effect.check_notifications(|access| Answered(access))])
		Allow(asker) => ({ ..model, reminders: Asking }, [Effect.ask_notifications(asker, |access| Answered(access))])
		Answered(NotAsked(asker)) => ({ ..model, reminders: NotAsked(asker) }, [])
		Answered(Denied) => ({ ..model, reminders: Off }, [])
		Answered(Allowed(scheduler)) => scheduling(model, scheduler)
		Came(came) => (came_of(model, came), [])
	}

## Every card's reminder, in place of the ones before.
scheduling : Model, Notifications.Scheduler -> (Model, List(Effect(Msg)))
scheduling = |model, scheduler| (
	{ ..model, reminders: On({ scheduler, last: Scheduling }) },
	[Effect.schedule_notifications(scheduler, model.cards, |came| Came(came))],
)
```
10. **Start a job** for what takes a while: a wait (`Job.after`), a request (`Job.fetch`), or long work
   in Roc (`Job.in_background`). `Effect.start` starts one.
   `Effect.latest` starts one in place of the last under the same name, and `Effect.stop` stops it; a
   job stopped is never heard. A request goes only to a website the app lists in `program.websites`, `Only(["https://example.com"])`;
   one to any other is answered `NotListed` and never sent, and a redirect is followed only to a website
   on the list, with the request's own headers; any other is handed back. A website written wrong fails `roc check`. `Anywhere` is for an app whose addresses the person
   gives, such as a feed reader. A search as the person types waits for a pause, then asks:
<!-- snippet: platform/examples/search/main.roc#latest -->
```roc
update : Model, Msg -> (Model, List(Effect(Msg)))
update = |model, msg|
	match msg {
		Typed("") => ({ words: "", results: NothingAsked }, [Effect.stop("search")])
		# Each keystroke starts the wait again, and drops the search before.
		Typed(words) => ({ ..model, words }, [Effect.latest("search", Job.after(Milliseconds(300), Paused(words)))])
		Paused(words) => ({ ..model, results: Searching }, [Effect.latest("search", Job.fetch(search_for(words), |answer| Answered(answer)))])
		Answered(answer) => ({ ..model, results: results_of(answer) }, [])
	}

search_for : Str -> Http.Request
search_for = |words| Http.get("https://example.com/search").with_query("q", words)
```
   Background work leaves taps and drawing free. It sees the model as it was when asked and copies
   nothing, and up to four jobs run at once. `Job.in_steps` says how far it has got and can be stopped between
   two steps; one function (`Job.in_background`) runs to its end once begun:
<!-- snippet: platform/examples/primes/main.roc#background -->
```roc
update : Model, Msg -> (Model, List(Effect(Msg)))
update = |model, msg|
	match (msg, model.primes) {
		(Tapped, _) => ({ ..model, taps: model.taps + 1 }, [])
		(Count, _) => ({ ..model, primes: Counting(none) }, [Effect.latest("count", counting(model.below))])
		(Reached(tally), _) => ({ ..model, primes: Counting(tally) }, [])
		(Found(count), _) => ({ ..model, primes: Counted(count) }, [])
		(Stop, Counting(tally)) => ({ ..model, primes: Stopped(tally) }, [Effect.stop("count")])
		(Stop, _) => (model, [])
	}

## The primes below `end`, counted ten thousand numbers at a time.
counting : U64 -> Job(Msg)
counting = |end|
	Job.in_steps({
		from: none,
		step: |tally| if (tally.next >= end) Done(tally.found) else More(counted(tally, U64.min(tally.next + 10_000, end))),
		progress: |tally| Reached(tally),
		done: |count| Found(count),
	})
```
   `FakeHost` ends a wait at once and does background work itself; answer a request with `Responded`.
11. **Move the screen** with effects, by the names the view gives its parts (`Draw.named`): focus in a
   field, a scroll to a part, the keyboard away. A name not on the screen within a second is let be:
<!-- snippet: platform/tests/screen-sim/main.roc#focus -->
```roc
# The field comes with this turn, and takes focus.
AddNote => ({ ..model, field: There }, [Effect.focus("note")])
Noted(note) => ({ ..model, note }, [])
Done => (model, [Effect.hide_keyboard])
ToEnd => (model, [Effect.scroll_to("end")])
```
12. **Test the app with `FakeHost`**, which answers each effect as the host would, until none is
   left. A test gives only the answers its app asks for (`FakeHost.Answer`: `Status` for access,
   `Fetched` for a read, in the host's words, `Imported` for a picked file, `Loaded`, `Saved`, `Date`, `NotificationStatus`,
   `NotificationOutcome`), and the fake stops,
   naming the kind, on a question it has no answer for, or on two answers of one kind.
   `FakeHost.opened` gives the messages a file opened into the app makes, `FakeHost.returned` those of
   a return. Name it only inside
   `expect`s:
<!-- snippet: platform/examples/contacts/main.roc#fake-host -->
```roc
# Granted: checked at launch, then read, listed whole.
expect FakeHost.settled(init(), program, [Status(Full), Fetched(Read({ reach: All, cards: [ada] }))]).book == Listed({ reach: All, contacts: [AddressBook.contact_of(ada)] })
```
13. **Test its screens as a person uses them** with `UiTest` (packages/ui): steps, each a thing done or
   a thing seen.
<!-- snippet: platform/examples/gallery/Tour.roc#ui-test -->
```roc
tests : List(UiTest)
tests = [
	{
		name: "a glass poured, then cleared",
		steps: [
			OpenTab("Controls"),
			See("0.5 of 2.0 litres"),
			Choose({ of: "size", choice: "Large" }),
			Choose({ of: "drink", choice: "Tea" }),
			See("A glass of Tea"),
			Tap("pour"),
			See("1.0 of 2.0 litres"),
			Tap("clear"),
			Answer("Keep"),
			See("1.0 of 2.0 litres"),
			Tap("clear"),
			Answer("Clear"),
			See("Nothing yet of 2.0 litres"),
		],
	},
```
   `UiTest.run` takes the steps at once, in `roc test`:
<!-- snippet: platform/examples/gallery/main.roc#ui-test-run -->
```roc
expect {
	tried = |test| UiTest.run(test, { model: start, view, hear: |model, msg| FakeHost.settled(update(model, msg), program, []) })
	Tour.tests.map(tried).all(|end| end.is_ok())
}
```
   `UiTest.run_slowly` holds every answer back until a step says `Arrive`, so a test can do things while the
   app waits:
<!-- snippet: platform/examples/shopping/phone/main.roc#slow-test -->
```roc
# The server is slow, and the person types meanwhile: what they typed stays, and they can add it once it answers.
expect {
	test = {
		name: "typing while the server is slow",
		steps: [
			Do([See("Asking the server"), Type({ into: "typed", words: "Tea" })]),
			Arrive(First),
			Do([See("Up to date"), See("Tea"), Miss("Milk"), Tap("add"), See("Asking the server")]),
			Arrive(First),
			Do([See("Up to date")]),
		],
	}
	UiTest.run_slowly(test, FakeHost.slowly(init(), program, [responded(200, "[]")])).is_ok()
}
```
   The same tests run on a simulator, by real taps, from
   [`RocUITests.swift`](../packages/ui/uitest/RocUITests.swift) in the app's UI test target.
   [`ui-tests.roc`](examples/gallery/ui-tests.roc) writes them out for it, and
   [`gallery-sim`](tests/gallery-sim/run.sh) shows the whole run.

`roc-swiftui` does the steps from here for you: it builds and opens an app that is only a `main.roc`
and an `Info.plist`. Do them yourself to put Roc screens in a Swift app of your own.

14. **Define Roc's runtime symbols** (`roc_alloc`, `roc_realloc`, `roc_dealloc`, `roc_dbg`,
   `roc_expect_failed`, `roc_crashed`): compile `packages/view/runtime/Runtime.c` with clang and the
   glue on its include path, or a file of the app's own, and use `host/Bridging.h` as the
   bridging header. A failed `expect` is reported and the app goes on; a `crash` stops it.
<!-- snippet: platform/examples/gallery/ios/build.sh#runtime -->
```sh
clang -c -target "$target" -isysroot "$sdk" -Wall -Wextra -Werror -I "$work" "$view/runtime/Runtime.c" -o "$work/Runtime.o"
```
15. **Build in the services the app uses.** `scripts/services.sh <archive> <folder>` reads them from the Roc
   archive and fills the folder with their Swift and `Services.live()`. Compile it with
   `host/`, and run it again whenever the archive changes.
16. **Start the app on iOS with `RocApp`**, handing it the services, the thread Roc runs on,
   the app's `Info.plist` and what draws each turn's patches (here into `packages/ui`'s
   `RocViews`). `Services.live(native:)` makes the app's own services with `native`. To put another in
   place of a live one, hand `Services(…)` each the app uses by name, as `.made(…)`.
   The file picker shows over the frontmost view controller of the scene in the foreground.
<!-- snippet: platform/ios/ReadyApp.swift#start -->
```swift
_app = State(
    initialValue: RocApp(
        services: .live(native: natives.service),
        roc: RocThread(stackSize: 8 << 20),
        // A boundary: Bundle's Info.plist is a property list, there for every app bundle.
        info: Bundle.main.infoDictionary ?? [:], draw: screen.apply, move: screen.move))
```

## Listening while the model says so

`subscriptions` gives everything the app listens to for a model: a clock (`Subscription.every`), a service of your
own (`Subscription.listen`), the person coming back (`Subscription.returning`). After each turn the platform starts
what is new in the list and stops what has gone, so nothing is left going in a state that has no use for it:
<!-- snippet: platform/examples/stopwatch/main.roc#every -->
```roc
## The clock goes only while the stopwatch runs: nothing starts it or stops it but the model.
subscriptions : Model -> List(Subscription(Msg))
subscriptions = |model|
	match model {
		Running(_) => [Subscription.every(Milliseconds(100), Tick)]
		Stopped(_) => []
	}

update : Model, Msg -> (Model, List(Effect(Msg)))
update = |model, msg|
	match (msg, model) {
		(Start, Stopped(tenths)) => (Running(tenths), [])
		(Stop, Running(tenths)) => (Stopped(tenths), [])
		(Tick, Running(tenths)) => (Running(tenths + 1), [])
		_ => (model, [])
	}
```
A test makes things happen, and only what the model subscribes to is heard:
<!-- snippet: platform/examples/stopwatch/main.roc#every-test -->
```roc
expect FakeHost.after(Running(0), program, [FakeHost.passed(Milliseconds(100)), FakeHost.passed(Milliseconds(100))], []) == Running(2)
expect FakeHost.after(Stopped(7), program, [FakeHost.passed(Milliseconds(100))], []) == Stopped(7)
```

## A service or a view of your own

For what the platform has no service for (a sensor, a camera, a connection), write one in Swift. What
passes between it and Roc is text, in a form you pick. Say that form once for each way it goes, and the rest of
the app has types of its own:
<!-- snippet: platform/examples/own/main.roc#own-services -->
```roc
## The boat, as the app listens to it: asked for its places, it says each as `x,y`, in metres.
boat : Native.Listening([Places], Ui.Spot)
boat = Native.listening({ name: "boat", ask: |Places| "places", read: place_of })

## The boat, as the app tells it where to go.
helm : Native.Telling(Ui.Spot)
helm = Native.telling({ name: "boat", write: |{ x, y }| "${x.to_str()},${y.to_str()}" })
```

The app [subscribes](#listening-while-the-model-says-so) to what it says, and tells it things:
<!-- snippet: platform/examples/own/main.roc#own-listen -->
```roc
## The boat is listened to while it sails: casting off starts that, and mooring stops it.
subscriptions : Model -> List(Subscription(Msg))
subscriptions = |model|
	match model {
		Sailing(_) => [Subscription.listen(boat, Places, boat_said)]
		Moored | Lost(_) => []
	}

update : Model, Msg -> (Model, List(Effect(Msg)))
update = |model, msg|
	match (msg, model) {
		(Cast, _) => (Sailing([]), [])
		(Moor, _) => (Moored, [])
		(Sent(place), _) => (model, [Effect.tell(helm, place)])
		(Reached(place), Sailing(been)) => (Sailing(been.append(place).take_last(200)), [])
		(Reached(_), _) => (model, [])
		(Arrived, _) => (Moored, [])
		(RanAground(why), _) => (Lost(why), [])
	}

## What the boat says, as a message.
boat_said : Native.Heard(Ui.Spot) -> Msg
boat_said = |heard|
	match heard {
		Said(place) => Reached(place)
		Ended(Finished) => Arrived
		Ended(Broke(why)) => RanAground(why)
	}
```
A view of your own stands where Roc places it. It fills its frame, and may say things back
(`Draw.native_heard`):
<!-- snippet: platform/examples/own/main.roc#own-view -->
```roc
Draw.native({ name: "dial", words: been.len().to_str(), height: Fixed(80) }),
```
The Swift is one class, `AppNatives`, that makes each by its name; it is made once, so a view and a
service may share what they hold. Put it in a file `Natives.swift` beside `main.roc`: in `native/`, or
in `ios/` or `mac/` if it is for one of them alone. `roc-swiftui` finds it:
<!-- snippet: platform/examples/own/native/Natives.swift#natives -->
```swift
/// What the app brings: a boat, and a dial.
final class OwnNatives: Natives {
    init() {}

    func service(_ name: String) -> (any NativeService)? {
        name == "boat" ? Boat() : nil
    }

    func view(_ name: String, words: String, say: @escaping @MainActor (String) -> Void) -> AnyView? {
        name == "dial" ? AnyView(Gauge(value: min(Double(words) ?? 0, 60), in: 0...60) { Text("Places") }) : nil
    }
}

/// What the app brings of its own.
typealias AppNatives = OwnNatives

/// A boat that says where it is, twice a second, on its way to where it was last sent.
final class Boat: NativeService {
    private var (x, y) = (100.0, 150.0)
    private var goal = (x: 300.0, y: 180.0)

    /// Its places, `x,y`, until the listening is stopped.
    func listen(_ asking: String) -> AsyncThrowingStream<String, any Error> {
        AsyncThrowingStream { said in
            let sailing = Task {
                while !Task.isCancelled {
                    x += (goal.x - x) / 10
                    y += (goal.y - y) / 10
                    said.yield("\(Int(x)),\(Int(y))")
                    try? await Task.sleep(for: .milliseconds(500))
                }
            }
            said.onTermination = { _ in sailing.cancel() }
        }
    }

    /// Sends it to `x,y`.
    func tell(_ words: String) {
        let place = words.split(separator: ",").compactMap { Double($0) }
        if place.count == 2 { goal = (place[0], place[1]) }
    }
}
```
In a test, `FakeHost` says what the service would:
<!-- snippet: platform/examples/own/main.roc#own-test -->
```roc
# The boat says two places, then runs aground.
expect {
	sailed = |then| FakeHost.after(Sailing([]), program, [FakeHost.said(boat, "10,20"), FakeHost.said(boat, "30,40")].concat(then), [])
	sailed([]) == Sailing([{ x: 10, y: 20 }, { x: 30, y: 40 }]) and sailed([FakeHost.ended(boat, Broke("aground"))]) == Lost("aground")
}
```

`FakeHost.did` says which named job an update starts or stops, and what it tells a service.
What Roc can draw itself needs no Swift: `Draw.drawing` draws shapes on a plan in units of your own.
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

## On a Mac

`roc-swiftui run-mac <folder>` builds the same app for this Mac (macOS 15 or later) and opens it in
one window. It reads `Info-mac.plist` in place of `Info.plist`, and signs with `Entitlements-mac.plist`,
if the app has them. This needs no Xcode, unless the app has Swift of its own: a
release carries its Swift compiled, and Roc links your app to it. `OPT=speed` leaves out a debug build's checks. A file is picked in the open panel, and `Effect.open_settings` opens System
Settings at its privacy page.

## Tests

- `mise run platform-test`: each example's Roc tests and its Swift harness (launch, each answer as
  a turn, taps and typing, birthdays and addresses read from iOS's own `CNContact` and parsed,
  a file imported through a fake picker, a count saved and loaded through real files, the date in two time zones, notifications
  scheduled in order, and no leaks), an answer of the wrong kind or given
  twice refused by the compiler, and the contacts and gallery examples built for the iOS
  simulator.
  Each example is also checked to be built with the services it uses and no others (`tests/services`).
- `mise run leave-unforged`: no example makes its own permission.
- `mise run platform-sim`: the contacts example on a new simulator with a live address book,
  access granted (birthdays, Feb 29 with and without a year, and an address among the rows),
  revoked and never asked. Not part of `mise run check`.
- `mise run platform-picker-sim`: the contacts example in a window (`tests/picker-sim`), on a new
  simulator: an XCUITest drives the live document picker (a file in the app's folder On My
  iPhone picked and read, and a picker cancelled), and a vCard opened into the app with
  `simctl openurl` is read and shown. Not part of `mise run check`.
- `mise run platform-swipe-sim`: the gallery on a new simulator, its card swiped, dragged short and
  scrolled past by an XCUITest. Not part of `mise run check`.
- `mise run platform-swipe-down-sim`: a card swiped down (`tests/swipe-down-sim`) on a new simulator,
  also over words that scroll.
- `mise run platform-reminders-sim`: notifications at typed times (`tests/reminders-sim`) on a new simulator: iOS's prompt allowed, a
  banner seen with the app open and one from the Home Screen, and a set replaced before it showed.
  About five minutes. Not part of `mise run check`.
