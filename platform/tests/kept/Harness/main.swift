// The generic platform's storage, driven through the kept example: a count loaded at launch and
// saved after each tap, in order, with a fake storage and with real files; and nothing leaks.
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

let roc = RocThread(stackSize: 8 << 20)

/// The app launched on `storage`, before any answer.
@MainActor
func start(_ storage: any StorageService) -> (TreeApp, Shown) {
    let shown = Shown()
    let app = TreeApp(
        services: Services(
            addressBook: FakeAddressBook(.denied), settings: FakeSettings(), fileImport: FakeFileImport(),
            storage: storage, dates: FakeDates(), notifications: FakeNotifications()),
        roc: roc, info: [:], draw: shown.apply)
    return (app, shown)
}

/// The app launched on `storage`, once its count is loaded.
@MainActor
func launched(_ storage: any StorageService) async -> (TreeApp, Shown) {
    let (app, shown) = start(storage)
    await app.idle()
    return (app, shown)
}

@MainActor
func run() async {
    do {
        let storage = FakeStorage()
        let (app, shown) = start(storage)
        check("before the load answers, the count is loading", shown.texts == ["Loading"], "shows \(shown.texts)")
        await app.idle()
        check("nothing saved: the count starts at none", shown.texts == ["0", "+", "Kept"], "shows \(shown.texts)")
        // Three taps before any save is done, the first save the slowest.
        storage.delays = [50, 10, 0]
        for _ in 0..<3 { app.event([1], "action") }
        check("a count not saved yet says so", shown.texts == ["3", "+", "Keeping"], "shows \(shown.texts)")
        await app.idle()
        check(
            "saves land in the order asked, the slowest first; the last is what is kept",
            storage.finished == ["load count", "save count 1", "save count 2", "save count 3"]
                && storage.kept == ["count": Array("3".utf8)] && shown.texts == ["3", "+", "Kept"],
            "finished \(storage.finished), shows \(shown.texts)")
        let (_, again) = await launched(storage)
        check("the next launch has the count", again.texts == ["3", "+", "Kept"], "shows \(again.texts)")
        storage.refusal = "the phone is full"
        app.event([1], "action")
        await app.idle()
        check(
            "a save that fails says why",
            shown.texts == ["4", "+", "Not kept: the phone is full"], "shows \(shown.texts)")
    }
    do {
        // The app goes with a save under way and another waiting: both land, and their boxes are freed.
        let before = contacts_live_blocks()
        let storage = FakeStorage()
        var app: TreeApp? = start(storage).0
        await app?.idle()
        storage.delays = [50]
        app?.event([1], "action")
        app?.event([1], "action")
        app = nil
        check(
            "the app goes with saves in flight: what they asked is freed",
            contacts_live_blocks() == before, "\(contacts_live_blocks() - before) blocks live")
        for _ in 0..<1000 where storage.finished.count < 3 { await Task.yield() }
        check(
            "the app goes with saves in flight: they still land, in order",
            storage.finished == ["load count", "save count 1", "save count 2"], "finished \(storage.finished)")
    }
    await files()
}

/// The live storage on real files.
@MainActor
func files() async {
    let place = FileManager.default.temporaryDirectory.appending(path: "kept-test-\(UUID().uuidString)")
    defer { try? FileManager.default.removeItem(at: place) }
    let folder = place.appending(path: "Storage")
    do {
        let (app, _) = await launched(LiveStorage(folder: folder))
        for _ in 0..<20 { app.event([1], "action") }
        await app.idle()
        let (_, shown) = await launched(LiveStorage(folder: folder))
        check(
            "files: twenty taps, and the next launch has them",
            shown.texts == ["20", "+", "Kept"], "shows \(shown.texts)")
    }
    let storage = LiveStorage(folder: folder)
    let names = ["", ".", "../escaped", "a/b", "a b", "a%20b", "A", "a", "é", "%"]
    check("files: a name never saved has nothing", await storage.load("never") == .nothingSaved)
    for (index, name) in names.enumerated() {
        let saved = await storage.save([UInt8(index)], as: name)
        check("files: saves under \"\(name)\"", saved == .saved, "\(saved)")
    }
    var apart = true
    for (index, name) in names.enumerated() where await storage.load(name) != .loaded([UInt8(index)]) { apart = false }
    check("files: any name is a place of its own", apart)
    do {
        let outside = try FileManager.default.contentsOfDirectory(atPath: place.path)
        let inside = try FileManager.default.contentsOfDirectory(atPath: folder.path)
        check(
            "files: no name reaches outside the folder, and no half-written file is left",
            outside == ["Storage"] && inside.count == names.count + 1, "outside \(outside), inside \(inside)")
        check("files: no bytes are kept as none", await storage.save([], as: "empty") == .saved)
        check("files: and load as none, not as nothing saved", await storage.load("empty") == .loaded([]))

        // Something is there and cannot be read: not the same as nothing saved.
        try FileManager.default.createDirectory(
            at: folder.appending(path: "broken.saved"), withIntermediateDirectories: true)
        if case .unreadable(let why) = await storage.load("broken") {
            check("files: what cannot be read says why", !why.isEmpty)
        } else {
            check("files: what cannot be read says why", false)
        }

        // A save that fails leaves what was there.
        try FileManager.default.setAttributes([.posixPermissions: 0o500], ofItemAtPath: folder.path)
        let refused = await storage.save([9], as: "a")
        try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: folder.path)
        if case .unsaved(let why) = refused {
            check("files: a save that fails says why", !why.isEmpty)
        } else {
            check("files: a save that fails says why", false, "\(refused)")
        }
        check("files: and leaves what was there", await storage.load("a") == .loaded([7]))
    } catch {
        check("the test's files are made", false, "\(error)")
    }
}

await run()
exit(failures == 0 ? 0 : 1)
