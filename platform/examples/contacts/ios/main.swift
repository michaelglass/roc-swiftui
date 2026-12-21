// The contacts example on the simulator, with the live address book: launched, run until no
// answer is in flight, and what shows printed, one text a line, between markers the run script
// reads. No view: the example is the service through Roc, not drawing (the gallery draws). With
// no window, its file picker has nothing to show over: a tap here would come back `Unreadable`,
// and the simulator run does not tap it (the contacts test's fake picker covers it).
import Foundation

@MainActor
func run() async {
    let shown = Shown()
    // readme: start
    let app = TreeApp(
        services: Services(
            addressBook: LiveAddressBook(), settings: LiveSettings(),
            fileImport: LiveFileImport.overForegroundScene(), storage: LiveStorage(),
            dates: LiveDates(), notifications: LiveNotifications()),
        roc: RocThread(stackSize: 8 << 20),
        // A boundary: Bundle's Info.plist is a property list, there for every app bundle.
        info: Bundle.main.infoDictionary ?? [:], draw: shown.apply)
    // readme: end
    await app.idle()
    print("SHOWN-BEGIN")
    for text in shown.texts { print(text) }
    print("SHOWN-END")
}

await run()
fflush(stdout)
exit(0)
