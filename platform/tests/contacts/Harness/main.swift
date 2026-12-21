// The generic platform's effects, driven through the contacts example with a fake address
// book: launch, each answer as a turn, a tap that asks, and nothing leaks.
import Foundation

var failures = 0

@MainActor
func check(_ what: String, _ ok: Bool, _ otherwise: @autoclosure () -> String = "") {
    if ok {
        print("ok \(what)")
    } else {
        print("FAIL \(what) \(otherwise())")
        failures += 1
    }
}

let ada = AddressBook.Contact(
    emails: ["ada@example.com"], id: AddressBook.ContactId(id: "1"), name: .named("Ada Lovelace"),
    phones: ["+44 20 7946 0000"])
let nameless = AddressBook.Contact(
    emails: [], id: AddressBook.ContactId(id: "2"), name: .unnamed, phones: ["+1 555 0100"])

/// Roc's thread for every app the tests start: the contacts list is shallow, and 8 MiB is a
/// thread's usual stack.
let roc = RocThread(stackSize: 8 << 20)

/// What shows when access is denied: where to allow it, and a button that opens it.
let denied = ["No access: allow it in Settings, Privacy, Contacts", "Open Settings"]

/// The Settings app every launch is handed; `opens` counts across the tests.
let settings = FakeSettings()

/// The example's Info.plist, as far as the host reads it: the words iOS shows when it asks.
let info: [String: Any] = ["NSContactsUsageDescription": "The example lists your contacts."]

/// The app launched on `contacts`, run until no answer is in flight; what shows, and the app.
@MainActor
func launched(_ contacts: FakeAddressBook, info: [String: Any] = info) async -> (TreeApp, Shown) {
    let shown = Shown()
    let app = TreeApp(
        services: Services(addressBook: contacts, settings: settings), roc: roc, info: info, draw: shown.apply)
    await app.idle()
    return (app, shown)
}

@MainActor
func run() async {
    check(
        "the address book's words are its Info.plist key, found only as words; Settings needs none",
        Service.missingUsage([.addressBook, .settings], in: info).isEmpty
            && Service.missingUsage([.addressBook], in: [:]) == ["NSContactsUsageDescription"]
            && Service.missingUsage([.addressBook], in: ["NSContactsUsageDescription": ""])
                == ["NSContactsUsageDescription"]
            && Service.missingUsage([.addressBook], in: ["NSContactsUsageDescription": 1])
                == ["NSContactsUsageDescription"]
            && Service.missingUsage([.settings], in: [:]).isEmpty)
    do {
        let contacts = FakeAddressBook(.full, reading: .contacts([ada, nameless]))
        let (_, shown) = await launched(contacts)
        check(
            "granted: checked once, read once, never asked; both listed",
            (contacts.checks, contacts.asks, contacts.reads) == (1, 0, 1)
                && shown.texts == [
                    "2 contacts", "Ada Lovelace, +44 20 7946 0000, ada@example.com", "No name, +1 555 0100",
                ],
            "calls \((contacts.checks, contacts.asks, contacts.reads)), shows \(shown.texts)")
    }
    do {
        let contacts = FakeAddressBook(.limited, reading: .contacts([ada]))
        let (_, shown) = await launched(contacts)
        check(
            "limited: read, and listed as the contacts the person chose",
            contacts.reads == 1 && shown.texts.first == "1 contacts you chose", "shows \(shown.texts)")
    }
    do {
        let contacts = FakeAddressBook(.denied)
        let (_, shown) = await launched(contacts)
        check(
            "denied: never asked, never read; says where to allow it",
            (contacts.asks, contacts.reads) == (0, 0)
                && shown.texts == denied, "shows \(shown.texts)")
    }
    do {
        let contacts = FakeAddressBook(.restricted)
        let (_, shown) = await launched(contacts)
        check(
            "restricted: never asked, never read",
            (contacts.asks, contacts.reads) == (0, 0) && shown.texts == ["No access: this device does not allow it"],
            "shows \(shown.texts)")
    }
    do {
        let contacts = FakeAddressBook(.notDetermined, prompt: .answered(.full), reading: .contacts([ada]))
        let (app, shown) = await launched(contacts)
        check(
            "not asked: a button to ask, nothing asked or read yet",
            (contacts.asks, contacts.reads) == (0, 0)
                && shown.texts == ["This app lists your contacts.", "Allow access"],
            "shows \(shown.texts)")
        app.event([1], "click")
        await app.idle()
        check(
            "the tap asks once, and once granted the list is read",
            (contacts.asks, contacts.reads) == (1, 1) && shown.texts.first == "1 contacts", "shows \(shown.texts)")
    }
    do {
        let contacts = FakeAddressBook(.notDetermined, prompt: .answered(.denied))
        let (app, shown) = await launched(contacts)
        app.event([1], "click")
        await app.idle()
        check(
            "the person says no: asked once, never read",
            (contacts.asks, contacts.reads) == (1, 0)
                && shown.texts == denied, "shows \(shown.texts)")
    }
    do {
        // Access granted at the check, then taken away in Settings before the read: iOS refuses it.
        let contacts = FakeAddressBook(.full, reading: .refused(.denied))
        let (_, shown) = await launched(contacts)
        check(
            "access taken away before the read: the refusal brings the new access",
            contacts.reads == 1 && shown.texts == denied,
            "shows \(shown.texts)")
    }
    do {
        // Access reset in Settings after the check: the refusal brings a button to ask, and the
        // app does not read again.
        let contacts = FakeAddressBook(.full, reading: .refused(.notDetermined))
        let (_, shown) = await launched(contacts)
        check(
            "access reset before the read: a button to ask, read once, nothing more",
            contacts.reads == 1 && shown.texts == ["This app lists your contacts.", "Allow access"],
            "read \(contacts.reads) times, shows \(shown.texts)")
    }
    do {
        let contacts = FakeAddressBook(.full, reading: .failed("the store is locked"))
        let (_, shown) = await launched(contacts)
        check(
            "a failed read says why",
            shown.texts == ["Could not read your contacts: the store is locked"], "shows \(shown.texts)")
    }
    do {
        let contacts = FakeAddressBook(.denied)
        let (app, shown) = await launched(contacts)
        let before = settings.opens
        app.event([1], "click")
        await app.idle()
        check(
            "denied: the button opens Settings once, and nothing else changes",
            settings.opens == before + 1 && (contacts.asks, contacts.reads) == (0, 0) && shown.texts == denied,
            "opened \(settings.opens - before), shows \(shown.texts)")
    }
    do {
        // The prompt is up, never answered, when the app goes: the question's box goes with it.
        let before = contacts_live_blocks()
        let contacts = FakeAddressBook(.notDetermined, prompt: .leftUp)
        var app: TreeApp? = TreeApp(
            services: Services(addressBook: contacts, settings: settings), roc: roc, info: info, draw: Shown().apply)
        await app?.idle()
        app?.event([1], "click")
        while contacts.asks == 0 { await Task.yield() }
        app = nil
        check(
            "the app goes with the prompt up: the question it asked is freed",
            contacts_live_blocks() == before, "\(contacts_live_blocks() - before) blocks live")
    }
}

// run.sh: a launch whose Info.plist lacks the words iOS shows must stop, naming the key.
if CommandLine.arguments.dropFirst().first == "no-usage" {
    _ = await launched(FakeAddressBook(.full), info: [:])
    print("FAIL launched with no NSContactsUsageDescription")
    exit(1)
}

await run()
check("nothing leaks", contacts_live_blocks() == 0, "\(contacts_live_blocks()) blocks live")
// Every box went back to Roc through an entry: none was left to its deinit, the backstop.
let unhanded = RocUnhanded.freed.load(ordering: .relaxed)
check("no box was freed by its deinit", unhanded == 0, "\(unhanded) freed unhanded")
exit(failures == 0 ? 0 : 1)
