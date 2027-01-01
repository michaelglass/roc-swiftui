// Waits, requests and `Effect.latest`, driven through the search example: one search for a burst of
// keystrokes, an older search stopped and never heard, and nothing left behind. Then the live web
// service against a server on this Mac.
import Foundation

let roc = RocThread(stackSize: 8 << 20)

func found(_ words: String) -> Result<Http.Response, Http.Failure> {
    .success(Http.Response(body: Array(words.utf8), headers: [], status: 200))
}

@MainActor
func run() async {
    let before = contacts_live_blocks()
    do {
        let web = FakeHttp()
        let shown = Shown()
        let app = RocApp(services: Services(http: .made(web)), roc: roc, info: [:], draw: shown.apply, move: shown.move)
        let start = ContinuousClock.now
        for words in ["t", "te", "tea"] { app.event([0], "input", Array(words.utf8)) }
        await web.reached(1)
        let waited = ContinuousClock.now - start
        check(
            "three keystrokes make one search, after the pause",
            web.sent.map(\.url) == ["https://example.com/search?q=tea"] && waited >= .milliseconds(300),
            "\(web.sent.map(\.url)) after \(waited)")
        app.event([0], "input", Array("teapot".utf8))
        check("typing on keeps what shows", shown.texts[1] == "Searching", "\(shown.texts)")
        await web.reached(2)
        check("the older search is stopped", web.stopped == ["https://example.com/search?q=tea"], "\(web.stopped)")
        web.answer(1, found("1 teapot"))
        await app.idle()
        check("the newer one's answer shows", shown.texts == ["teapot", "1 teapot"], "\(shown.texts)")
        app.event([0], "input", Array("x".utf8))
        app.event([0], "input", [])
        await app.idle()
        try? await Task.sleep(for: .milliseconds(400))
        check(
            "a wait stopped sends nothing", web.sent.count == 2 && shown.texts == ["", "Type to search"],
            "\(web.sent.count) sent, \(shown.texts)")
    }
    do {
        let web = FakeHttp()
        let app = RocApp(services: Services(http: .made(web)), roc: roc, info: [:], draw: { _ in }, move: { _ in })
        app.event([0], "input", Array("gone".utf8))
        await web.reached(1)
        app.event([0], "input", Array("gone too".utf8))
    }
    try? await Task.sleep(for: .milliseconds(400))
    check(
        "nothing leaks, an app gone mid-wait included", contacts_live_blocks() == before,
        "\(contacts_live_blocks() - before) blocks live")
    await live(ProcessInfo.processInfo.environment["SERVER"]!)
}

/// The live service, each method and failure.
@MainActor
func live(_ server: String) async {
    let web = LiveHttp()
    func said(_ method: Http.Method, _ path: String, _ headers: [Http.Header] = [], redirects: Redirects? = nil)
        async
        -> String
    {
        switch await web.send(
            Http.Request(headers: headers, method: method, url: server + path), redirects: redirects ?? .only([server]))
        {
        case .success(let response): "\(response.status) \(String(decoding: response.body, as: UTF8.self))"
        case .failure(let failure): "\(failure)"
        }
    }
    let get = await said(.get, "/a?b=c%20d", [Http.Header(name: "X-Word", value: "hello")])
    check("a GET with a header", get == "200 GET|/a?b=c%20d||hello|", get)
    let post = await said(.post(bytes: Array("{}".utf8), contentType: "application/json"), "/p")
    check("a POST with a body", post == "200 POST|/p|application/json||{}", post)
    let put = await said(.put(bytes: Array("x".utf8), contentType: "text/plain"), "/p")
    let patch = await said(.patch(bytes: Array("y".utf8), contentType: "text/plain"), "/p")
    let delete = await said(.delete, "/p")
    let head = await said(.head, "/p")
    check(
        "PUT, PATCH, DELETE and HEAD",
        put == "200 PUT|/p|text/plain||x" && patch == "200 PATCH|/p|text/plain||y" && delete == "200 DELETE|/p|||"
            && head == "200 ", "\([put, patch, delete, head])")
    let missing = await said(.get, "/missing")
    check("a 404 is a response", missing.hasPrefix("404 "), missing)
    if case .success(let response) = await web.send(
        Http.Request(headers: [], method: .get, url: server + "/a"), redirects: .only([server]))
    {
        check(
            "the server's headers", response.headers.contains(Http.Header(name: "X-Said", value: "yes")),
            "\(response.headers)")
    } else {
        check("the server's headers", false)
    }
    for url in ["", "tea", "file:///etc/hosts", "http://"] {
        let answer = await web.send(Http.Request(headers: [], method: .get, url: url), redirects: .only([server]))
        check("\"\(url)\" is no web address", answer == .failure(.badUrl(url)), "\(answer)")
    }
    if case .failure(.failed(let why)) = await web.send(
        Http.Request(headers: [], method: .get, url: "http://127.0.0.1:1/"), redirects: .only([server]))
    {
        check("no server there: iOS's words", !why.isEmpty)
    } else {
        check("no server there: iOS's words", false)
    }
    // The same server by its other name is another site.
    let other = server.replacing("127.0.0.1", with: "localhost")
    let elsewhere = "/to/" + other + "/b"
    let within = await said(.get, "/to/" + server + "/b")
    check("a redirect within the site is followed", within == "200 GET|/b|||", within)
    let left = await said(.get, elsewhere)
    check("a redirect to a site not listed is the answer, and is not followed", left == "302 ", left)
    let twice = await said(.get, "/to/" + server + elsewhere)
    check("nor is one a followed redirect leads to", twice == "302 ", twice)
    let listed = await said(.get, "/to/" + server + elsewhere, redirects: .only([server, other]))
    check("a redirect to another site the app lists is followed", listed == "200 GET|/b|||", listed)
    let key = [Http.Header(name: "X-Word", value: "secret")]
    let kept = await said(.get, "/to/" + server + "/b", key)
    check("a followed redirect keeps the app's headers within the site", kept == "200 GET|/b||secret|", kept)
    for redirects in [Redirects.only([server, other]), .anywhere] {
        let bare = await said(.get, elsewhere, key, redirects: redirects)
        check("and takes none to another site", bare == "200 GET|/b|||", bare)
    }
    let anywhere = await said(.get, elsewhere, redirects: .anywhere)
    check("an app that may go anywhere follows it", anywhere == "200 GET|/b|||", anywhere)
    let start = ContinuousClock.now
    let slow = Task { await said(.get, "/slow") }
    try? await Task.sleep(for: .milliseconds(100))
    slow.cancel()
    _ = await slow.value
    check("a request stopped gives up at once", ContinuousClock.now - start < .seconds(2))
}

await run()
exit(failures == 0 ? 0 : 1)
