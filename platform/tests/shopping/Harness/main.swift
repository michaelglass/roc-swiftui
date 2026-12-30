// The shopping list's app, asking the example's own server (run.sh starts it, its list empty).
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

/// The live web, the app's own address replaced with the test server's.
@MainActor
final class TestServer: HttpService {
    private let web = LiveHttp()
    private let server = ProcessInfo.processInfo.environment["SERVER"]!

    func send(_ request: Http.Request, redirects: Redirects) async -> Result<Http.Response, Http.Failure> {
        let url = request.url.replacingOccurrences(of: "http://localhost:8000", with: server)
        return await web.send(
            Http.Request(headers: request.headers, method: request.method, url: url), redirects: redirects)
    }
}

@MainActor
func run() async {
    let before = contacts_live_blocks()
    do {
        let shown = Shown()
        let app = RocApp(
            services: Services(http: .made(TestServer())), roc: roc, info: [:], draw: shown.apply, move: shown.move)
        await app.idle()
        check("it opens on the server's list", shown.texts == ["Shopping", "Add", "Up to date"], "\(shown.texts)")
        for item in ["  Tea ", "Käse \"mild\""] {
            app.event([1], "text", Array(item.utf8))
            app.event([2], "action")
            await app.idle()
        }
        check(
            "items added show, as the server has them",
            shown.texts == ["Shopping", "Add", "Up to date", "Tea", "Käse \"mild\""], "\(shown.texts)")
    }
    do {
        let shown = Shown()
        let app = RocApp(
            services: Services(http: .made(TestServer())), roc: roc, info: [:], draw: shown.apply, move: shown.move)
        await app.idle()
        check("another phone sees them", shown.texts.suffix(2) == ["Tea", "Käse \"mild\""], "\(shown.texts)")
    }
    check("nothing leaks", contacts_live_blocks() == before, "\(contacts_live_blocks() - before) blocks live")
}

await run()
exit(failures == 0 ? 0 : 1)
