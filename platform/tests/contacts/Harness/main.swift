// The generic platform's effects, driven through the contacts example with a fake address
// book and a fake file picker: launch, each answer as a turn, a tap that asks, a contact's
// birthday and addresses read from iOS's own `CNContact` and parsed by Roc, a file imported, and
// nothing leaks.
import Contacts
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

let ada = AddressBook.Card(
    addresses: [], birthday: .undated, emails: ["ada@example.com"], id: AddressBook.ContactId(id: "1"),
    name: .named("Ada Lovelace"), phones: ["+44 20 7946 0000"])
let nameless = AddressBook.Card(
    addresses: [], birthday: .undated, emails: [], id: AddressBook.ContactId(id: "2"), name: .unnamed,
    phones: ["+1 555 0100"])

/// A contact as iOS holds it, with a birthday of `parts` and the addresses given, read as the live
/// address book reads one (`LiveAddressBook.card`).
func card(
    _ id: String, _ given: String, birthday parts: DateComponents?,
    addresses: [CNLabeledValue<CNPostalAddress>] = []
) -> AddressBook.Card {
    let contact = CNMutableContact()
    contact.givenName = given
    contact.birthday = parts
    contact.postalAddresses = addresses
    let read = LiveAddressBook.card(contact)
    // iOS's identifier is new for each contact made: the test's own keeps the rows apart.
    return AddressBook.Card(
        addresses: read.addresses, birthday: read.birthday, emails: read.emails,
        id: AddressBook.ContactId(id: id), name: read.name, phones: read.phones)
}

/// An address with every field filled in but the postal code, labelled home.
let home: CNLabeledValue<CNPostalAddress> = {
    let address = CNMutablePostalAddress()
    address.street = "12 St James's Square"
    address.city = "London"
    address.country = "United Kingdom"
    address.isoCountryCode = "gb"
    return CNLabeledValue(label: CNLabelHome, value: address)
}()

/// An address with only a city, and no label.
let unlabelled = CNLabeledValue<CNPostalAddress>(
    label: nil,
    value: {
        let address = CNMutablePostalAddress()
        address.city = "Paris"
        return address
    }())

/// A US address with every field iOS keeps, under a label the person wrote.
let springfield: CNLabeledValue<CNPostalAddress> = {
    let address = CNMutablePostalAddress()
    address.street = "1 Main St"
    address.subLocality = "Downtown"
    address.city = "Springfield"
    address.subAdministrativeArea = "Sangamon"
    address.state = "IL"
    address.postalCode = "62701"
    address.country = "United States"
    address.isoCountryCode = "us"
    return CNLabeledValue(label: "lab", value: address)
}()

/// What the app shows below the address book before any file is asked for: the button.
let importButton = ["Import a file"]

/// Roc's thread for every app the tests start: the contacts list is shallow, and 8 MiB is a
/// thread's usual stack.
let roc = RocThread(stackSize: 8 << 20)

/// What shows when access is denied: where to allow it, and a button that opens it.
let denied = ["No access: allow it in Settings, Privacy, Contacts", "Open Settings"] + importButton

/// The Settings app every launch is handed; `opens` counts across the tests.
let settings = FakeSettings()

/// The example's Info.plist, as far as the host reads it: the words iOS shows when it asks.
let info: [String: Any] = [
    "NSContactsUsageDescription": "The example lists your contacts.",
    "CFBundleDocumentTypes": [["CFBundleTypeName": "vCard", "LSItemContentTypes": ["public.vcard"]]],
]

/// The app launched on `contacts` and `files`, run until no answer is in flight; what shows, and
/// the app.
@MainActor
func launched(
    _ contacts: FakeAddressBook, files: FakeFileImport = FakeFileImport(), info: [String: Any] = info
) async -> (RocApp, Shown) {
    let shown = Shown()
    let app = RocApp(
        services: Services(addressBook: .made(contacts), fileImport: .made(files), settings: .made(settings)),
        roc: roc, info: info, draw: shown.apply, move: shown.move)
    await app.idle()
    return (app, shown)
}

@MainActor
func run() async {
    /// What is wrong with an Info.plist holding `list`, for an app with `uses`; `nil` for nothing.
    func wrong(_ uses: [Service], _ list: [String: Any]) -> String? {
        do throws(InfoPlist.Mistake) { try InfoPlist(list).check(words: uses.flatMap(\.usageKeys)) } catch {
            return error.what
        }
        return nil
    }
    let wordless = "has no NSContactsUsageDescription: add the words iOS shows when the app asks"
    check(
        "the address book's words are its Info.plist key, found only as words; the rest need none",
        wrong(Service.allCases, info) == nil && wrong([.addressBook], [:]) == wordless
            && wrong([.addressBook], ["NSContactsUsageDescription": ""]) == wordless
            && wrong([.addressBook], ["NSContactsUsageDescription": 1]) == wordless
            && wrong(Service.allCases.filter { $0 != .addressBook }, [:]) == nil)
    do {
        let contacts = FakeAddressBook(.full, reading: .contacts([ada, nameless]))
        let (_, shown) = await launched(contacts)
        check(
            "granted: checked once, read once, never asked; both listed",
            (contacts.checks, contacts.asks, contacts.reads) == (1, 0, 1)
                && shown.texts == [
                    "2 contacts", "Ada Lovelace, +44 20 7946 0000, ada@example.com", "No name, +1 555 0100",
                ] + importButton,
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
            (contacts.asks, contacts.reads) == (0, 0)
                && shown.texts == ["No access: this device does not allow it"] + importButton,
            "shows \(shown.texts)")
    }
    do {
        let contacts = FakeAddressBook(.notDetermined, prompt: .answered(.full), reading: .contacts([ada]))
        let (app, shown) = await launched(contacts)
        check(
            "not asked: a button to ask, nothing asked or read yet",
            (contacts.asks, contacts.reads) == (0, 0)
                && shown.texts == ["This app lists your contacts.", "Allow access"] + importButton,
            "shows \(shown.texts)")
        app.event([0, 1], "action")
        await app.idle()
        check(
            "the tap asks once, and once granted the list is read",
            (contacts.asks, contacts.reads) == (1, 1) && shown.texts.first == "1 contacts", "shows \(shown.texts)")
    }
    do {
        let contacts = FakeAddressBook(.notDetermined, prompt: .answered(.denied))
        let (app, shown) = await launched(contacts)
        app.event([0, 1], "action")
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
            contacts.reads == 1 && shown.texts == ["This app lists your contacts.", "Allow access"] + importButton,
            "read \(contacts.reads) times, shows \(shown.texts)")
    }
    do {
        let contacts = FakeAddressBook(.full, reading: .failed("the store is locked"))
        let (_, shown) = await launched(contacts)
        check(
            "a failed read says why",
            shown.texts == ["Could not read your contacts: the store is locked"] + importButton,
            "shows \(shown.texts)")
    }
    do {
        let contacts = FakeAddressBook(.denied)
        let (app, shown) = await launched(contacts)
        let before = settings.opens
        app.event([0, 1], "action")
        await app.idle()
        check(
            "denied: the button opens Settings once, and nothing else changes",
            settings.opens == before + 1 && (contacts.asks, contacts.reads) == (0, 0) && shown.texts == denied,
            "opened \(settings.opens - before), shows \(shown.texts)")
    }
    do {
        var made: [String] = []
        func noted<Made>(_ name: String, _ service: Made) -> Made {
            made.append(name)
            return service
        }
        let app = RocApp(
            services: Services(
                addressBook: .made(noted("addressBook", FakeAddressBook(.denied))),
                fileImport: .made(noted("fileImport", FakeFileImport())),
                settings: .made(noted("settings", FakeSettings()))),
            roc: roc, info: info, draw: Shown().apply, move: { _ in })
        check(
            "a launch makes every service in the app, asked for yet or not",
            made == ["addressBook", "fileImport", "settings"], "\(made)")
        await app.idle()
    }
    do {
        // The prompt is up, never answered, when the app goes: the question's box goes with it.
        let before = contacts_live_blocks()
        let contacts = FakeAddressBook(.notDetermined, prompt: .leftUp)
        var app: RocApp? = RocApp(
            services: Services(addressBook: .made(contacts)),
            roc: roc, info: info, draw: Shown().apply, move: { _ in })
        await app?.idle()
        app?.event([0, 1], "action")
        while contacts.asks == 0 { await Task.yield() }
        app = nil
        check(
            "the app goes with the prompt up: the question it asked is freed",
            contacts_live_blocks() == before, "\(contacts_live_blocks() - before) blocks live")
    }
    do {
        // The picker is up, never closed, when the app goes: the file's box goes with it.
        let before = contacts_live_blocks()
        let files = FakeFileImport(.leftUp)
        var app: RocApp? = RocApp(
            services: Services(addressBook: .made(FakeAddressBook(.denied)), fileImport: .made(files)),
            roc: roc, info: info, draw: Shown().apply, move: { _ in })
        await app?.idle()
        app?.event([1, 0], "action")
        while files.picks == 0 { await Task.yield() }
        app = nil
        check(
            "the app goes with the picker up: the file it asked for is freed",
            contacts_live_blocks() == before, "\(contacts_live_blocks() - before) blocks live")
        while files.closed == 0 { await Task.yield() }
        check("the app goes with the picker up: the picker is closed", files.closed == 1)
    }
    await birthdaysAndAddresses()
    await filesImported()
    await filesOpened()
    filesRead()
    await pickerWatched()
}

/// Birthdays and addresses read from iOS's own contacts (`CNContact`, through
/// `LiveAddressBook.card`) and parsed by Roc, as the list shows them.
@MainActor
func birthdaysAndAddresses() async {
    let contacts = FakeAddressBook(
        .full,
        reading: .contacts([
            card("1", "Leap", birthday: DateComponents(year: 2024, month: 2, day: 29), addresses: [home]),
            card("2", "Yearless", birthday: DateComponents(month: 2, day: 29), addresses: [unlabelled, home]),
            card("3", "Nonleap", birthday: DateComponents(year: 2023, month: 2, day: 29)),
            card("4", "Thirtieth", birthday: DateComponents(month: 2, day: 30)),
            card("5", "Unborn", birthday: nil),
        ]))
    let (_, shown) = await launched(contacts)
    let homeLine = "home: 12 St James's Square, London, United Kingdom (gb)"
    check(
        "Feb 29 round-trips with its year and without; an impossible date reads as unreadable, iOS's parts kept; addresses as given",
        shown.texts == [
            "5 contacts",
            "Leap, born 29 February 2024, \(homeLine)",
            "Yearless, born 29 February, Paris, \(homeLine)",
            "Nonleap, birthday unreadable: 2023-2-29",
            "Thirtieth, birthday unreadable: ?-2-30",
            "Unborn",
        ] + importButton,
        "shows \(shown.texts)")
    check(
        "the host passes iOS's date parts on unchecked, a year left out as absent",
        LiveAddressBook.dated(DateComponents(month: 2, day: 30))
            == .parts(day: .given(30), month: .given(2), year: .absent)
            && LiveAddressBook.dated(nil) == .undated)
    check(
        "an address's fields come as iOS gives them, empty when never filled in, its label typed or the person's own",
        card("6", "Home", birthday: nil, addresses: [home, unlabelled, springfield]).addresses == [
            AddressBook.PostalAddress(
                city: "London", country: "United Kingdom", isoCountryCode: "gb", label: .home, postalCode: "",
                state: "", street: "12 St James's Square", subAdministrativeArea: "", subLocality: ""),
            AddressBook.PostalAddress(
                city: "Paris", country: "", isoCountryCode: "", label: .unlabelled, postalCode: "", state: "",
                street: "", subAdministrativeArea: "", subLocality: ""),
            AddressBook.PostalAddress(
                city: "Springfield", country: "United States", isoCountryCode: "us", label: .custom("lab"),
                postalCode: "62701", state: "IL", street: "1 Main St", subAdministrativeArea: "Sangamon",
                subLocality: "Downtown"),
        ])
    check(
        "iOS's own labels are typed by their constants",
        [CNLabelHome, CNLabelWork, CNLabelSchool, CNLabelOther, nil].map(LiveAddressBook.label) == [
            .home, .work, .school, .other, .unlabelled,
        ])
}

/// A file imported through the picker: the button asks once, and the outcome shows below it.
@MainActor
func filesImported() async {
    for (outcome, said) in [
        (FileImport.Outcome.picked(bytes: [104, 105, 33], name: "notes.txt"), "notes.txt: 3 bytes"),
        (.cancelled, "No file picked"),
        (.unreadable("the file is gone"), "Could not read the file: the file is gone"),
    ] {
        let files = FakeFileImport(.answered(outcome))
        let (app, shown) = await launched(FakeAddressBook(.denied), files: files)
        check("a launch asks for no file", files.picks == 0)
        app.event([1, 0], "action")
        await app.idle()
        check(
            "the import button picks once, and the outcome shows: \(said)",
            files.picks == 1 && shown.texts == denied + [said], "picked \(files.picks), shows \(shown.texts)")
    }
}

/// A file opened into the app from elsewhere, heard through `program.opening`, and the launch
/// check of the document types the app's Info.plist declares.
@MainActor
func filesOpened() async {
    let vcard = URL(filePath: "/tmp/ada.vcf")
    for (opening, said) in [
        (FileImport.Opened.received(bytes: Array("BEGIN".utf8), name: "ada.vcf"), "Opened ada.vcf: 5 bytes"),
        (.unreadable("too large"), "Could not read the file opened: too large"),
    ] {
        let files = FakeFileImport(opening: opening)
        let (app, shown) = await launched(FakeAddressBook(.denied), files: files)
        app.open(vcard)
        await app.idle()
        check(
            "a file opened into the app is read once and heard: \(said)",
            files.opened == [vcard] && files.picks == 0 && shown.texts == denied + [said],
            "opened \(files.opened), shows \(shown.texts)")
    }
    /// What is wrong with an app that takes `taken` and whose Info.plist holds `list`; `nil` for nothing.
    func wrong(_ taken: [String], _ list: [String: Any]) -> String? {
        do throws(InfoPlist.Mistake) { _ = try Opening(taken: taken, in: InfoPlist(list)) } catch { return error.what }
        return nil
    }
    let differ = "CFBundleDocumentTypes do not match program.opening: "
    check(
        "the document types taken must be those Info.plist declares, each way",
        wrong(["public.vcard"], info) == nil && wrong([], [:]) == nil
            && wrong(["public.vcard"], [:]) == differ + "public.vcard is taken but not declared"
            && wrong([], info) == differ + "public.vcard is declared but not taken")
    /// An Info.plist declaring `types` as one document type, or by extension only (`extensions`).
    func declaring(_ types: [String], extensions: [String] = []) -> [String: Any] {
        let entry: [String: Any] =
            types.isEmpty
            ? ["CFBundleTypeName": "Cards", "CFBundleTypeExtensions": extensions]
            : ["CFBundleTypeName": "Cards", "LSItemContentTypes": types]
        return ["CFBundleDocumentTypes": [entry]]
    }
    check(
        "document types match ignoring case, and by conformance: a declared type taken through a wider one",
        wrong(["public.vcard"], declaring(["Public.VCard"])) == nil
            && wrong(["public.text"], declaring(["public.vcard"])) == nil
            && wrong(["public.vcard"], declaring(["public.text"])) == differ
                + "public.vcard is taken but not declared; public.text is declared but not taken"
            && wrong(["com.example.unknown"], declaring(["COM.example.Unknown"])) == nil)
    check(
        "a document type declared by extension only is refused, by name",
        wrong(["public.vcard"], declaring([], extensions: ["vcf"]))
            == "CFBundleDocumentTypes: Cards is declared by extension only: declare its LSItemContentTypes")
}

/// Files read as the live picker and "Open in" read them (`FileReading`): whole, a package
/// refused, a file over the limit refused, a missing one unreadable.
@MainActor
func filesRead() {
    let folder = FileManager.default.temporaryDirectory.appending(path: "contacts-test-\(UUID().uuidString)")
    defer { try? FileManager.default.removeItem(at: folder) }
    let notes = folder.appending(path: "notes.txt")
    let package = folder.appending(path: "Report.rtfd")
    let empty = folder.appending(path: "empty.txt")
    do {
        try FileManager.default.createDirectory(at: package, withIntermediateDirectories: true)
        try Data("hi!".utf8).write(to: notes)
        try Data().write(to: empty)
        try Data("{\\rtf1}".utf8).write(to: package.appending(path: "TXT.rtf"))
    } catch {
        check("the test's files are written", false, "\(error)")
        return
    }
    check(
        "a file is read whole, with its name",
        FileReading.read(notes) == .file(name: "notes.txt", bytes: [104, 105, 33]))
    check("an empty file is read as no bytes", FileReading.read(empty) == .file(name: "empty.txt", bytes: []))
    check(
        "a file over the limit is refused, saying so",
        FileReading.read(notes, limit: 2) == .unreadable("too large: notes.txt is 3 bytes, over the limit of 2"))
    check(
        "a package is refused, saying so",
        FileReading.read(package)
            == .unreadable("Report.rtfd is a package or a folder, not one file: it cannot be read whole"))
    // `/tmp` is `/private/tmp` by a symlink, as a phone's `/var` is `/private/var`: a copy in the
    // Inbox is known by either path, and nothing outside it is.
    let documents = URL(filePath: "/tmp/contacts-test-\(UUID().uuidString)", directoryHint: .isDirectory)
    let inbox = documents.appending(path: "Inbox", directoryHint: .isDirectory)
    defer { try? FileManager.default.removeItem(at: documents) }
    do {
        try FileManager.default.createDirectory(at: inbox, withIntermediateDirectories: true)
        try Data("hi".utf8).write(to: inbox.appending(path: "ada.vcf"))
    } catch {
        check("the test's inbox is written", false, "\(error)")
        return
    }
    let privateCopy = URL(filePath: "/private" + inbox.appending(path: "ada.vcf").path)
    check(
        "a copy in the Inbox is known through a symlinked path, either way round",
        FileReading.inInbox(privateCopy, documents: documents)
            && FileReading.inInbox(
                inbox.appending(path: "ada.vcf"), documents: URL(filePath: "/private" + documents.path))
            && !FileReading.inInbox(URL(filePath: "/private" + documents.path + "/ada.vcf"), documents: documents)
            && !FileReading.inInbox(notes, documents: documents))
    let missing = FileReading.read(folder.appending(path: "gone.txt"))
    check(
        "a missing file is unreadable",
        { if case .unreadable = missing { true } else { false } }(), "\(missing)")
}

/// A fake presenter: what `PickerWatch` hears of a picker that comes, never comes, or is still
/// coming, as `LiveFileImport` drives it.
@MainActor
func pickerWatched() async {
    let patience = Duration.milliseconds(100)
    let notes = URL(filePath: "/tmp/notes.txt")

    // Refused: never appears, nothing presents it.
    let refused = PickerWatch(patience: patience)
    let unshown = await withCheckedContinuation { done in
        refused.show(done, present: {}) { false }
    }
    check("a picker that never appears, with nothing presenting it, answers notShown", unshown == .notShown)

    // Appears at once; picked well after the patience ran out.
    let shown = PickerWatch(patience: patience)
    let picked = await withCheckedContinuation { done in
        shown.show(done, present: { shown.appear() }) { false }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(400))
            shown.give(.picked(notes))
        }
    }
    check("a picker that appeared is waited for past the patience", picked == .picked(notes))

    // Still coming (presented, not yet appeared) when the patience runs out: waited for.
    let coming = PickerWatch(patience: patience)
    let late = await withCheckedContinuation { done in
        coming.show(done, present: {}) { true }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(400))
            coming.give(.cancelled)
        }
    }
    check("a picker still being presented when the patience runs out is waited for", late == .cancelled)

    // Closed before it was shown: never presented, cancelled.
    let closing = PickerWatch(patience: patience)
    var presents = 0
    var dismissals = 0
    closing.close { dismissals += 1 }
    let closed = await withCheckedContinuation { done in
        closing.show(done, present: { presents += 1 }) { false }
    }
    check(
        "a picker closed before it was shown is never presented, and answers cancelled",
        closed == .cancelled && presents == 0 && dismissals == 0)

    // Closed while up: dismissed once, cancelled; a later report is dropped.
    let up = PickerWatch(patience: patience)
    let gone = await withCheckedContinuation { done in
        up.show(done, present: { up.appear() }) { true }
        up.close { dismissals += 1 }
        up.give(.picked(notes))
    }
    check("a picker closed while up is dismissed once and answers cancelled", gone == .cancelled && dismissals == 1)
}

// run.sh: a launch whose Info.plist lacks the words iOS shows must stop, naming the key.
if CommandLine.arguments.dropFirst().first == "no-usage" {
    _ = await launched(FakeAddressBook(.full), info: info.filter { $0.key != "NSContactsUsageDescription" })
    print("FAIL launched with no NSContactsUsageDescription")
    exit(1)
}
// run.sh: a launch whose Info.plist declares no document type the app takes must stop, naming it.
if CommandLine.arguments.dropFirst().first == "no-document-types" {
    _ = await launched(FakeAddressBook(.full), info: info.filter { $0.key != "CFBundleDocumentTypes" })
    print("FAIL launched with no CFBundleDocumentTypes")
    exit(1)
}

await run()
check("nothing leaks", contacts_live_blocks() == 0, "\(contacts_live_blocks()) blocks live")
// Every box went back to Roc through an entry: none was left to its deinit, the backstop.
let unhanded = RocUnhanded.freed.load(ordering: .relaxed)
check("no box was freed by its deinit", unhanded == 0, "\(unhanded) freed unhanded")
exit(failures == 0 ? 0 : 1)
