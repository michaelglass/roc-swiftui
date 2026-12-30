// The app's own service, driven through its example: what the service says, told what the app tells
// it, its end and its failure, a listening stopped, and nothing leaks.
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

/// A boat the test speaks for.
@MainActor
final class FakeBoat: NativeService {
    private(set) var told: [String] = []
    private(set) var asked: [String] = []
    /// The listenings that have ended, whoever ended them.
    private(set) var over = 0
    private var says: AsyncThrowingStream<String, any Error>.Continuation?

    let usageKeys: [String]

    /// A boat whose service asks the person with the words of `usageKeys`.
    init(usageKeys: [String] = []) { self.usageKeys = usageKeys }

    func listen(_ asking: String) -> AsyncThrowingStream<String, any Error> {
        asked.append(asking)
        return AsyncThrowingStream { said in
            says = said
            said.onTermination = { _ in Task { @MainActor in self.over += 1 } }
        }
    }

    func tell(_ words: String) { told.append(words) }
    func say(_ words: String) { says?.yield(words) }
    func end(_ why: (any Error)? = nil) { says?.finish(throwing: why) }
}

/// Why the fake boat fails.
struct Aground: LocalizedError {
    var errorDescription: String? { "aground" }
}

let roc = RocThread(stackSize: 8 << 20)

/// Lets the main actor's other tasks go on until `done`, or two seconds have passed.
@MainActor
func until(_ done: () -> Bool) async {
    for _ in 0..<2000 where !done() { try? await Task.sleep(for: .milliseconds(1)) }
}

@MainActor
func start(_ boat: FakeBoat) -> (RocApp, Shown) {
    let shown = Shown()
    let services = Services(native: { $0 == "boat" ? boat : nil })
    return (RocApp(services: services, roc: roc, info: [:], draw: shown.apply, move: shown.move), shown)
}

@MainActor
func run() async {
    let before = contacts_live_blocks()
    do {
        let boat = FakeBoat()
        let (app, shown) = start(boat)
        app.event([3], "action")
        check("casting off listens, in the app's words", boat.asked == ["places"], "\(boat.asked)")
        app.event([2], "spot", Array("120,40".utf8))
        check("a tap on the lake is told to the boat", boat.told == ["120,40"], "\(boat.told)")
        let drawn = shown.root
        for place in ["1,2", "3,4", "5,6"] { boat.say(place) }
        boat.end()
        await until { shown.texts.first == "Moored" }
        check("the end is heard after all it said", shown.texts.first == "Moored" && drawn != nil, "\(shown.texts)")
        app.event([3], "action")
        boat.end(Aground())
        await until { shown.texts.first == "Lost: aground" }
        check("a failure says why", shown.texts.first == "Lost: aground", "\(shown.texts)")
        app.event([3], "action")
        app.event([3], "action")
        await until { boat.over == 3 }
        check("mooring stops the listening, and the service hears it", boat.over == 3, "\(boat.over)")
        boat.say("7,8")
        try? await Task.sleep(for: .milliseconds(20))
        check("a boat stopped is not heard", shown.texts.first == "Moored", "\(shown.texts)")
        app.event([3], "action")
        check("it can be listened to again", boat.asked.count == 4, "\(boat.asked)")
    }
    try? await Task.sleep(for: .milliseconds(50))
    check(
        "nothing leaks, an app gone while it listened included", contacts_live_blocks() == before,
        "\(contacts_live_blocks() - before) blocks live")
}

/// Runs this program again, as `wordless`, and hands back what it said on its way out.
func ranWordless() throws -> (status: Int32, said: String) {
    let again = Process()
    let said = Pipe()
    again.executableURL = URL(fileURLWithPath: CommandLine.arguments[0])
    again.arguments = ["wordless"]
    again.standardError = said
    try again.run()
    let words = String(decoding: said.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
    again.waitUntilExit()
    return (again.terminationStatus, words)
}

if CommandLine.arguments.contains("wordless") {
    let (app, _) = start(FakeBoat(usageKeys: ["NSCameraUsageDescription"]))
    FileHandle.standardError.write(Data("launched\n".utf8))
    app.event([3], "action")
    exit(0)
}

await run()
let wordless = try ranWordless()
check(
    "a service whose words Info.plist lacks stops the app when it is first used, not at launch",
    wordless.status != 0 && wordless.said.contains("launched")
        && wordless.said.contains("Info.plist has no NSCameraUsageDescription"), wordless.said)
exit(failures == 0 ? 0 : 1)
