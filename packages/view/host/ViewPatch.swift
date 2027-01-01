// The patches the view's diff writes (ViewDiff.c; Roc's own, `View.diff`, writes the same
// bytes, as a host's tests check), parsed once into typed ops. Their format is
// `packages/view/roc/View.roc`'s; an op of a kind not in it is a contract failure.

/// A node and everything in it, as a patch carries it.
indirect enum ViewNode: Equatable, Sendable {
    /// An element: its tag, its key, its attributes in order, the events it listens for, and what it holds.
    case element(tag: String, key: String, attributes: [(String, String)], events: [String], kids: [ViewNode])
    /// A text node and its words.
    case text(String)

    /// Equal when every part is; attributes compare pair by pair, in order.
    static func == (a: ViewNode, b: ViewNode) -> Bool {
        switch (a, b) {
        case (.text(let x), .text(let y)): x == y
        case (
            .element(let t, let k, let attrs, let events, let kids),
            .element(let t2, let k2, let attrs2, let events2, let kids2)
        ):
            t == t2 && k == k2 && attrs.map(\.0) == attrs2.map(\.0) && attrs.map(\.1) == attrs2.map(\.1)
                && events == events2 && kids == kids2
        case (.text, .element), (.element, .text): false
        }
    }
}

/// One op: what it does, at a path of child indexes from the view's root as the view stands
/// when the op is applied.
enum ViewPatch: Equatable, Sendable {
    /// A whole view, mounted where none was.
    case mount(ViewNode)
    /// A subtree put in at the path: under the path's parent, at the path's last index.
    case insert([Int], ViewNode)
    /// The node at the path taken out, with everything in it.
    case remove([Int])
    /// The node at the path replaced by a subtree (the whole view, for the empty path).
    case replace([Int], ViewNode)
    /// The element at the path given an attribute's value.
    case setAttribute([Int], name: String, value: String)
    /// The element at the path without an attribute.
    case removeAttribute([Int], name: String)
    /// The text node at the path given new words.
    case setText([Int], String)
    /// Every event the element at the path listens for.
    case setEvents([Int], [String])
    /// The children from the path's on, as many as the list, put in a new order: each given by
    /// where it was, counted from the path's.
    case order([Int], [Int])

    /// The ops `bytes` hold, in order.
    static func parse(_ bytes: [UInt8]) -> [ViewPatch] {
        var reader = PatchReader(bytes: bytes)
        var ops: [ViewPatch] = []
        while !reader.atEnd { ops.append(reader.op()) }
        return ops
    }
}

extension Array {
    /// The elements from `start` on, as many as `from`, put in a new order: each given by where
    /// it was, counted from `start`.
    mutating func reorder(from start: Int, _ from: [Int]) {
        let end = start + from.count
        guard end <= count else { fatalError("a view patch's order \(from)") }
        let were = self[start..<end]
        var taken = Array<Bool>(repeating: false, count: from.count)
        let now = from.map { was in
            guard taken.indices.contains(was), !taken[was] else { fatalError("a view patch's order \(from)") }
            taken[was] = true
            return were[start + was]
        }
        replaceSubrange(start..<end, with: now)
    }
}

private struct PatchReader {
    /// The patches' bytes.
    let bytes: [UInt8]
    /// The index of the next byte to read.
    var at = 0

    /// Whether every byte is read.
    var atEnd: Bool { at == bytes.count }

    /// The next byte.
    mutating func u8() -> UInt8 {
        guard at < bytes.count else { fatalError("view patches end early") }
        at += 1
        return bytes[at - 1]
    }

    /// The next two bytes, little-endian.
    mutating func u16() -> Int { Int(u8()) | Int(u8()) << 8 }

    /// The next four bytes, little-endian.
    mutating func u32() -> Int { Int(u8()) | Int(u8()) << 8 | Int(u8()) << 16 | Int(u8()) << 24 }

    /// The next text: its length in bytes, then its UTF-8.
    mutating func text() -> String {
        let n = u32()
        guard at + n <= bytes.count else { fatalError("view patches end inside a text") }
        defer { at += n }
        return String(decoding: bytes[at..<(at + n)], as: UTF8.self)
    }

    /// The next subtree: its kind (0 an element, 1 a text), then its parts.
    mutating func subtree() -> ViewNode {
        switch u8() {
        case 0:
            let tag = text()
            let key = text()
            let attributes = (0..<u32()).map { _ in (text(), text()) }
            let events = (0..<u32()).map { _ in text() }
            let kids = (0..<u32()).map { _ in subtree() }
            return .element(tag: tag, key: key, attributes: attributes, events: events, kids: kids)
        case 1: return .text(text())
        case let kind: fatalError("a view patch's node of kind \(kind)")
        }
    }

    /// The next op: its kind, its path, then what its kind carries.
    mutating func op() -> ViewPatch {
        let kind = u8()
        let path = (0..<Int(u8())).map { _ in u16() }
        switch kind {
        case 1:
            guard path.isEmpty else { fatalError("a view's mount at \(path)") }
            return .mount(subtree())
        case 2: return .insert(path, subtree())
        case 3: return .remove(path)
        case 4: return .replace(path, subtree())
        case 5: return .setAttribute(path, name: text(), value: text())
        case 6: return .removeAttribute(path, name: text())
        case 7: return .setText(path, text())
        case 8: return .setEvents(path, (0..<u32()).map { _ in text() })
        case 9: return .order(path, (0..<u32()).map { _ in u16() })
        default: fatalError("a view patch of kind \(kind)")
        }
    }
}
