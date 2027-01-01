// The gallery driven as its iOS host drives it, on the Mac: each turn's patches go into
// packages/ui's `RocViews`, which reads every element's words (a word the host does not draw
// stops the test), and each tap or keystroke goes back by the route the element carries.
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

/// The screen as the patches leave it, read as the host reads it before it draws.
@MainActor
final class Screen {
    private(set) var view = RocViews()

    /// Applies one turn's patches to the view at the top.
    func apply(_ bytes: [UInt8]) {
        view.apply(ViewPatch.parse(bytes), in: .top)
    }

    /// The view at the top, read: every element, every tab's page among them.
    func root() -> RocChild {
        view.root()
    }

    /// Where `route` reaches now, as the path Roc dispatches on.
    func path(_ route: Route) -> [UInt16]? {
        view.reach(route).map { $0.map(UInt16.init) }
    }
}

/// Every element in `child`, `child` first.
func elements(_ child: RocChild) -> [RocElement] {
    let kids: [RocChild] =
        switch child.element {
        case .vstack(_, let kids), .hstack(_, let kids), .box(_, let kids), .scroll(_, let kids),
            .longList(_, _, let kids, _):
            kids
        case .row(_, let kids, _): kids
        case .navigation(let root, let pushed, _): [root] + pushed
        case .sheet(_, let content, _), .until(_, let content), .named(_, let content), .swipe(_, let content, _, _, _):
            [content]
        case .layered(let behind, let front): [behind, front]
        case .tabBar(_, let above, let tabs): [above] + tabs.all.flatMap(\.content)
        case .text, .button, .textArea, .toggle, .segmented, .spacer, .more, .alert, .day, .symbol, .clock,
            .decimalField,
            .chart, .native, .drawing:
            []
        }
    return [child.element] + kids.flatMap(elements)
}

/// The route of the control UI tests know as `id`, for the event its kind hears.
func route(_ root: RocChild, _ id: String, _ event: String) -> Route? {
    let known = TestID.tested(id)
    for element in elements(root) {
        switch element {
        case .button(let props, _, let tap) where props.testID == known: return tap
        case .decimalField(let props, _, _, let change) where props.testID == known: return change
        case .segmented(let props, let change) where props.testID == known: return change
        case .textArea(let props, _, let input) where props.testID == known: return input
        case .toggle(let props, _, _, let change) where props.testID == known: return change
        case .row(let props, _, let select) where props.testID == known: return select
        case .swipe(let props, _, let left, let right, _) where props.testID == known:
            return event == "left" ? left : right
        case .alert(let props, let confirm, let cancel) where props.testID == known:
            return event == "confirm" ? confirm : cancel
        default: continue
        }
    }
    return nil
}

/// Every text shown, in order.
func texts(_ root: RocChild) -> [String] {
    elements(root).compactMap { if case .text(_, let words) = $0 { words } else { nil } }
}

/// Which rows a long list asks for.
@MainActor
func longLists() {
    typealias Rows = LongListRows
    check(
        "a long list asks for rows only near the end of those built",
        Rows.wanted(showing: 0..<10, built: 0..<40, count: 100) == nil
            && Rows.wanted(showing: 34..<44, built: 0..<40, count: 100) == 14..<64
            && Rows.wanted(showing: 90..<100, built: 60..<100, count: 100) == nil)
    check(
        "cut short under what showed, it asks for rows it has",
        Rows.wanted(showing: 400..<420, built: 30..<30, count: 30) == 30..<30
            || Rows.wanted(showing: 400..<420, built: 30..<30, count: 30) == nil)
    check(
        "what shows is within the list, scrolled past either end or empty",
        Rows.showing(offset: -80, room: 400, height: 40, count: 100) == 0..<8
            && Rows.showing(offset: 9999, room: 400, height: 40, count: 100) == 100..<100
            && Rows.showing(offset: 0, room: 400, height: 40, count: 0) == 0..<0)
}

@MainActor
func run() async {
    let screen = Screen()
    let roc = RocThread(stackSize: 8 << 20)
    do {
        let files = FakeFileImport()
        let app = RocApp(
            services: Services(fileImport: .made(files)),
            roc: roc, info: [:], draw: screen.apply, move: { _ in })
        await app.idle()
        app.open(URL(filePath: "/tmp/ada.vcf"))
        await app.idle()
        check("a file opened into the gallery, which takes none, is refused unread", files.opened.isEmpty)
        let first = screen.root()
        guard case .tabBar(_, _, let tabs) = first.element else {
            check("the gallery is a tab bar", false, "\(first.element)")
            exit(1)
        }
        check(
            "the host reads every element of every tab; Words is chosen",
            tabs.all.map(\.title) == ["Words", "Controls", "Log"] && tabs.chosen.title == "Words")
        check(
            "one view over another is read in that order, the front one frosted",
            elements(first).contains {
                guard case .layered(let behind, let front) = $0, case .box(let under, _) = behind.element,
                    case .box(let over, _) = front.element
                else { return false }
                return under.backdrop == nil && over.backdrop == .frosted
            })

        /// `id` hears `event` with `payload`, as the host sends it.
        func send(_ id: String, _ event: String, _ payload: [UInt8]) {
            guard let route = route(screen.root(), id, event), let path = screen.path(route) else {
                check("\(id) is on the screen", false)
                return
            }
            app.event(path, route.event, payload)
        }

        send("litres", "change", Array("1.5".utf8))
        check(
            "a number typed in the field turns Roc's model",
            texts(screen.root()).contains { $0.hasPrefix("1.5 of 2.0 litres") }, "\(texts(screen.root()))")
        send("size", "change", Array("Large".utf8))
        send("pour", "action", tapPayload)
        check(
            "a large glass pours half a litre", texts(screen.root()).contains { $0.hasPrefix("2.0 of 2.0 litres") },
            "\(texts(screen.root()))")
        send("clear", "action", tapPayload)
        let asked = elements(screen.root()).contains { if case .alert = $0 { true } else { false } }
        send("clear-asked", "confirm", tapPayload)
        check(
            "clearing asks, then empties the field",
            asked && texts(screen.root()).contains { $0.hasPrefix("Nothing yet") }, "\(texts(screen.root()))")
        let reminded = {
            elements(screen.root()).compactMap { if case .toggle(_, _, let isOn, _) = $0 { isOn } else { nil } }
        }
        let before = reminded()
        send("remind", "is-on", Array("false".utf8))
        check(
            "the toggle shows Roc's flag, and a flip turns it", before == [true] && reminded() == [false],
            "\(before), then \(reminded())")
        send("show-sheet", "action", tapPayload)
        let sheets = { elements(screen.root()).filter { if case .sheet = $0 { true } else { false } }.count }
        let up = sheets()
        send("done", "action", tapPayload)
        check("the sheet comes up, and goes with its button", up == 1 && sheets() == 0, "\(up), then \(sheets())")

        let rows = { elements(screen.root()).filter { if case .row = $0 { true } else { false } }.count }
        check("the log shows a page of days", rows() == 3, "\(rows()) rows")
        let more = elements(screen.root()).compactMap { if case .more(let shown) = $0 { shown } else { nil } }
        if let shown = more.first, let path = screen.path(shown) { app.event(path, shown.event, []) }
        check("its end, shown, inserts the next page of days", rows() == 6, "\(rows()) rows")

        let poured = { texts(screen.root()).filter { $0.hasSuffix("litres") } }
        send("glass", "right", [])
        let right = poured()
        send("glass", "left", [])
        check(
            "the card swiped right pours a glass, and left empties it",
            right.contains { $0.hasPrefix("0.5 of") } && poured().contains { $0.hasPrefix("Nothing yet") },
            "\(right), then \(poured())")
        // The card is 300 points wide: a third is 100, half 150.
        let cases: [(CGFloat, CGFloat, SwipeSide?)] = [
            (100, 100, .right), (-100, -100, .left), (99, 149, nil), (-99, -149, nil), (30, 150, .right),
            (-30, -150, .left), (200, -10, nil), (-200, 10, nil), (0, 500, nil),
        ]
        let wrong = cases.filter { SwipeSide.released(moved: $0.0, predicted: $0.1, width: 300) != $0.2 }
        check(
            "a swipe is a third across or a flick past half, and not one flicked back",
            wrong.isEmpty && SwipeSide.released(moved: 50, predicted: 50, width: 0) == nil, "\(wrong)")
        let down: [(CGFloat, CGFloat, Bool)] = [
            (100, 100, true), (99, 149, false), (30, 150, true), (200, -10, false), (-200, -200, false),
        ]
        let wrongDown = down.filter { SwipeSide.leaves(moved: $0.0, predicted: $0.1, width: 300) != $0.2 }
        check("a swipe down is as far or as fast, and never up", wrongDown.isEmpty, "\(wrongDown)")

        let days = elements(screen.root()).compactMap { if case .row(_, _, let select) = $0 { select } else { nil } }
        if let first = days.first, let path = screen.path(first) { app.event(path, first.event, tapPayload) }
        let pages = {
            elements(screen.root()).compactMap {
                if case .navigation(_, let pushed, let back) = $0 { (pushed, back) } else { nil }
            }
        }
        let opened = pages().first?.0.count
        if let back = pages().first?.1, let path = screen.path(back) { app.event(path, back.event, []) }
        check(
            "a day's row pushes its page, and going back pops it", opened == 1 && pages().first?.0.count == 0,
            "\(String(describing: opened)) pushed")
    }
    check("nothing leaks", contacts_live_blocks() == 0, "\(contacts_live_blocks()) blocks live")
}

/// A drawing's places, read from the words Roc sends: the lowest and highest a place may be among them.
@MainActor
func places() {
    let path = ViewNode.element(
        tag: "ui-shape-path", key: "",
        attributes: [
            ("points", "0,-5 -9223372036854775808,9223372036854775807 12,3"), ("shape", "open"), ("color", "label"),
            ("size", "1.5"), ("border", "solid"),
        ], events: [], kids: [])
    var views = RocViews()
    views.apply(
        [
            .mount(
                .element(
                    tag: "ui-drawing", key: "", attributes: [("across", "400"), ("down", "300")], events: [],
                    kids: [path]))
        ], in: .top)
    let read: [Spot] =
        if case .drawing(_, let shapes, _, _) = views.root().element, case .path(let spots, _, _, _, _)? = shapes.first
        {
            spots
        } else { [] }
    check(
        "a drawing's places are read exactly",
        read == [Spot(x: 0, y: -5), Spot(x: .min, y: .max), Spot(x: 12, y: 3)], "\(read)")
}

longLists()
places()
await run()
exit(failures == 0 ? 0 : 1)
