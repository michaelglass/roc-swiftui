// The generic platform's counter, driven as the iOS host drives a page: started, then taps and
// a keystroke by path, each turn's changes read with the host's own reader (ViewPatch).
import Foundation

/// The failures so far; the process exits 1 if there are any.
final class Checks {
    var failures = 0

    func expect(_ what: String, _ got: [ViewPatch], _ want: [ViewPatch]) {
        check(what, got == want, "got \(got), want \(want)")
    }

    /// A step that must turn, with these changes; it gives back the box to hold next. An ignored
    /// step fails as ignored, not as an empty list of changes, and a turn with none fails on `want`.
    func turned(_ what: String, _ step: consuming EventStep, _ want: [ViewPatch]) -> RocOpaqueBox {
        switch consume step {
        case .turned(let turn):
            expect(what, ViewPatch.parse(turn.patches), want)
            check("\(what), asking nothing of the host", turn.effects.isEmpty, "it asked \(turn.effects.count)")
            return turn.held
        case .ignored(let held):
            check(what, false, "it was ignored")
            return held
        }
    }

    func check(_ what: String, _ ok: Bool, _ otherwise: @autoclosure () -> String = "") {
        if ok {
            print("ok \(what)")
        } else {
            print("FAIL \(what) \(otherwise())")
            failures += 1
        }
    }
}

func main() {
    let checks = Checks()
    let started = Roc.programInit()
    checks.expect(
        "init mounts the count, two buttons and a note",
        ViewPatch.parse(started.mount),
        [
            .mount(
                .element(
                    tag: "ui-vstack", key: "", attributes: [], events: [],
                    kids: [
                        .element(tag: "ui-text", key: "", attributes: [], events: [], kids: [.text("0")]),
                        .element(tag: "ui-button", key: "", attributes: [], events: ["action"], kids: [.text("+")]),
                        .element(tag: "ui-button", key: "", attributes: [], events: ["action"], kids: [.text("-")]),
                        .element(
                            tag: "ui-text-area", key: "", attributes: [("text", "")], events: ["text"], kids: []),
                    ]))
        ])

    var held = started.held
    held = checks.turned(
        "+ sets the count to 1", Roc.programEvent(held.pointer, [1], "action", []), [.setText([0, 0], "1")])
    held = checks.turned(
        "- sets it back to 0", Roc.programEvent(held.pointer, [2], "action", []), [.setText([0, 0], "0")])
    held = checks.turned(
        "typing sets the note", Roc.programEvent(held.pointer, [3], "text", Array("hi".utf8)),
        [.setAttribute([3], name: "text", value: "hi")])

    // The box moved into Roc: whichever way the step went, the one to hold is the one it sent back.
    let before = held
    switch Roc.programEvent(held.pointer, [0], "action", []) {
    case .ignored(let back):
        held = back
        checks.check("a tap on the count is ignored, the box coming back as it went", back == before)
    case .turned(let turn):
        held = turn.held
        checks.check("a tap on the count is ignored, the box coming back as it went", false, "it turned")
    }

    // The C diff reads the app's view through the glue's header, whatever its message type.
    let fixture = roc_view_fixture()
    var view = fixture.view
    var counts = ViewDiffCounts()
    var out = [UInt8](repeating: 0, count: 4096)
    let written = withUnsafePointer(to: &view) { node in view_diff(nil, node, &out, out.count, &counts) }
    let mount = RocCore.readArray(fixture.mount, as: UInt8.self) { $0 }
    // `view_diff` says SIZE_MAX when its changes do not fit; Swift reads that `size_t` as an Int, -1.
    let fits = (0...out.count).contains(written)
    checks.check(
        "the C diff mounts Roc's bytes", fits && Array(out[0..<written]) == mount,
        fits ? "the bytes differ" : "they did not fit in \(out.count) bytes")
    // Its handlers are boxes only Roc can free: the fixture goes back whole.
    roc_view_fixture_drop(fixture)

    Roc.programDrop(held.pointer)
    checks.check("nothing leaks", contacts_live_blocks() == 0, "\(contacts_live_blocks()) blocks live")
    let unhanded = RocUnhanded.freed.load(ordering: .relaxed)
    checks.check("no box was freed by its deinit", unhanded == 0, "\(unhanded) freed unhanded")
    exit(checks.failures == 0 ? 0 : 1)
}

main()
