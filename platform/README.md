# platform

A Roc platform for iOS apps that use The Elm Architecture. The app gives a model, its messages, an
`update`, a `view` ([`packages/view`](../packages/view/README.md)) and the native services it uses.
The host draws each view, sends taps and keystrokes back, and does the effects the app asks for: for
now the address book (with each contact's birthday and postal addresses), the app's page in Settings,
a file the person picks, what the app keeps between launches, today's date, and notifications. It also waits, sends web requests, and runs long work in the background.

- `main.roc`: the platform. `Effect.roc` holds the effects, `Service.roc` the services,
  `AddressBook.roc` the address book's types, `FileImport.roc` a picked file's,
  `Storage.roc` a load's and a save's, `Http.roc` a request's, `Job.roc` what may be stopped, `Dates.roc` a date, `Notifications.roc` a notification, and `FakeHost.roc` a host for the app's own tests.
- `host/`: the Swift host. `RocApp` starts the app, applies its patches and does its effects;
  `RocWorkers` runs background work;
  each service is a protocol (`AddressBookService`, `SettingsService`, `FileImportService`,
  `StorageService`, `DatesService`, `NotificationsService`, `HttpService`) with a live one for iOS. `Bridging.h` is the Swift host's bridging header.
- `examples/`: `counter`, the smallest app; `clicker`, the same drawn with `packages/ui` (the repository's README shows it); `contacts`, a list behind iOS's permission prompt,
  with birthdays and addresses, and a file imported; `kept`, a count kept between launches; `today`, the date, asked again on each return; `primes`, long work in the background; `search`, a web search as the person types; `reminders`, notifications on set days; `gallery`, every element of
  [`packages/ui`](../packages/ui/README.md). The contacts and gallery examples' `ios/build.sh`
  builds each for the iOS simulator. The counter uses only `packages/view`, which has no
  vocabulary of its own, so it writes its tags (`ui-text`, `ui-button`) by hand; an app with
  `packages/ui` builds them with `Draw`.
- `tests/`: each example driven by a Swift harness on the Mac.

Paths below are from the repository's root.

## Using it

1. **Give the platform `program`**: `init` and `update` return the next model and the effects to
   do; `view` draws the model; `services` lists the native services the app uses; `opening` says
   which files the app takes when one is opened into it (`Closed`: none); `foreground`, what it hears
   when the person comes back to it (`Ignored`: nothing).
<!-- snippet: platform/examples/counter/main.roc#header -->
```roc
app [program] { pf: platform "../../main.roc", view: "../../../packages/view/roc/main.roc" }
```
<!-- snippet: platform/examples/counter/main.roc#program -->
```roc
Model : { count : I64, note : Str }

Msg : [Added, Taken, Noted(Str)]

program = { init, update, view, services, opening, foreground }

## The counter uses no native service.
services : List(Service)
services = []

## The counter takes no file opened into it.
opening : FileImport.Opening(Msg)
opening = Closed

## Coming back to the app changes nothing.
foreground : Foreground(Msg)
foreground = Ignored

init : () -> (Model, List(Effect(Msg)))
init = || ({ count: 0, note: "" }, [])
```
2. **Declare every service the app uses.** At launch the host checks that the app's
   `Info.plist` holds the words iOS shows for each (`NSContactsUsageDescription` for the address
   book) and stops, naming the key, if not. `Settings`, `FileImport`, `Storage`, `Dates`,
   `Http` and `Notifications` need no key (opening Settings, keeping the app's own files, reading the
   clock and using the web ask nothing, picking a file is the permission, and iOS's prompt for notifications has its own words), and are declared all the same. An effect of an undeclared
   service stops the app, and the host never makes one: an app that does not declare
   `Notifications` leaves the phone's notification centre to its own Swift.
<!-- snippet: platform/examples/contacts/main.roc#services -->
```roc
## The native services the list uses: the address book, Settings once access is denied, and a
## file the person picks.
services : List(Service)
services = [AddressBook, Settings, FileImport]
```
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
opening = Takes({ type: "public.vcard", more: [], opened: |file| Opened(file) })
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
   again when the person comes back: `foreground` names the message for that, which a launch, or
   Control Centre pulled over the app, does not send:
<!-- snippet: platform/examples/today/main.roc#today -->
```roc
## The date may have changed while the person was away.
foreground : Foreground(Msg)
foreground = Heard(Returned)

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
foreground : Foreground(Msg)
foreground = Heard(Returned)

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
10. **Start a job** for what takes a while: a wait (`Job.after`), a request (`Job.fetch`, which needs
   the `Http` service declared), or long work in Roc (`Job.in_background`). `Effect.start` starts one.
   `Effect.latest` starts one in place of the last under the same name, and `Effect.stop` stops it; a
   job stopped is never heard. A search as the person types waits for a pause, then asks:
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
   The same tests run on a simulator, by real taps, from
   [`RocUITests.swift`](../packages/ui/uitest/RocUITests.swift) in the app's UI test target.
   [`ui-tests.roc`](examples/gallery/ui-tests.roc) writes them out for it, and
   [`gallery-sim`](tests/gallery-sim/run.sh) shows the whole run.

`scripts/app.sh` does the steps from here for you: it builds and opens an app that is only a `main.roc`
and an `Info.plist`. Do them yourself to put Roc screens in a Swift app of your own.

14. **Define Roc's runtime symbols** (`roc_alloc`, `roc_realloc`, `roc_dealloc`, `roc_dbg`,
   `roc_expect_failed`, `roc_crashed`): compile `packages/view/runtime/Runtime.c` with clang and the
   glue on its include path, or a file of the app's own, and use `host/Bridging.h` as the
   bridging header. A failed `expect` is reported and the app goes on; a `crash` stops it.
<!-- snippet: platform/examples/gallery/ios/build.sh#runtime -->
```sh
clang -c -target "$target" -isysroot "$sdk" -Wall -Wextra -Werror -I "$work" "$view/runtime/Runtime.c" -o "$work/Runtime.o"
```
15. **Start the app on iOS with `RocApp`**, handing it the services, the thread Roc runs on,
   the app's `Info.plist` and what draws each turn's patches (here into `packages/ui`'s
   `RocViews`). `Services.live()` is every live one; hand `Services(…)` each by name to put one of
   your own in. Whichever, the host makes only those the app declares. The file picker shows over
   the frontmost view controller of the scene in the foreground.
<!-- snippet: platform/ios/ReadyApp.swift#start -->
```swift
_app = State(
    initialValue: RocApp(
        services: .live(),
        roc: RocThread(stackSize: 8 << 20),
        // A boundary: Bundle's Info.plist is a property list, there for every app bundle.
        info: Bundle.main.infoDictionary ?? [:], draw: screen.apply, move: screen.move))
```

## Tests

- `mise run platform-test`: each example's Roc tests and its Swift harness (launch, each answer as
  a turn, taps and typing, birthdays and addresses read from iOS's own `CNContact` and parsed,
  a file imported through a fake picker, a count saved and loaded through real files, the date in two time zones, notifications
  scheduled in order, and no leaks), an answer of the wrong kind or given
  twice refused by the compiler, and the contacts and gallery examples built for the iOS
  simulator.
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
