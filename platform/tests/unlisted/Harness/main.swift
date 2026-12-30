// A request to a website the app does not list never reaches the web service, and the app hears why.
import Foundation

let roc = RocThread(stackSize: 8 << 20)

@MainActor
func run() async -> Bool {
    let before = contacts_live_blocks()
    do {
        let web = FakeHttp()
        let shown = Shown()
        let app = RocApp(services: Services(http: .made(web)), roc: roc, info: [:], draw: shown.apply, move: shown.move)
        await web.reached(1)
        web.answer(0, .success(Http.Response(body: [], headers: [], status: 200)))
        await app.idle()
        guard web.sent.map(\.url) == ["https://listed.example/b"],
            shown.texts.sorted() == ["answered", "refused https://unlisted.example/a"]
        else {
            print("FAIL sent \(web.sent.map(\.url)), shows \(shown.texts)")
            return false
        }
        print("ok only the listed website is asked, and the app hears why the other was not")
    }
    guard contacts_live_blocks() == before else {
        print("FAIL \(contacts_live_blocks() - before) blocks live")
        return false
    }
    print("ok nothing leaks")
    return true
}

exit(await run() ? 0 : 1)
