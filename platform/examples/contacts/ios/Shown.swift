// The screen as the patches leave it, kept as a view of nodes, so the run (and the example's
// test) can read what shows: every text, in order. The contacts example draws no view.

@MainActor
final class Shown {
    /// The view on the screen, none before the first mount.
    private(set) var root: ViewNode?

    /// What Roc asked of the screen beside what it drew, in order.
    private(set) var moves: [ScreenMove] = []

    /// Notes what Roc asked of the screen.
    func move(_ to: ScreenMove) { moves.append(to) }

    /// Applies one turn's patches, in order.
    func apply(_ bytes: [UInt8]) {
        for patch in ViewPatch.parse(bytes) {
            switch patch {
            case .mount(let view): root = view
            case .insert(let path, let view): root = root.map { edited($0, path) { $0.insert(view, at: $1) } }
            case .remove(let path): root = root.map { edited($0, path) { $0.remove(at: $1) } }
            case .order(let path, let from): root = root.map { edited($0, path) { $0.reorder(from: $1, from) } }
            case .replace(let path, let view): root = root.map { replaced($0, path) { _ in view } }
            case .setText(let path, let words): root = root.map { replaced($0, path) { _ in .text(words) } }
            case .setAttribute, .removeAttribute, .setEvents: break
            }
        }
    }

    /// Every text on the screen, in order.
    var texts: [String] { root.map(Self.texts) ?? [] }

    private static func texts(_ node: ViewNode) -> [String] {
        switch node {
        case .text(let words): [words]
        case .element(_, _, _, _, let kids): kids.flatMap(texts)
        }
    }

    private func replaced(_ node: ViewNode, _ path: [Int], _ change: (ViewNode) -> ViewNode) -> ViewNode {
        guard let first = path.first else { return change(node) }
        guard case .element(let tag, let key, let attributes, let events, var kids) = node else {
            fatalError("a patch reaches into a text at \(path)")
        }
        kids[first] = replaced(kids[first], Array(path.dropFirst()), change)
        return .element(tag: tag, key: key, attributes: attributes, events: events, kids: kids)
    }

    /// `node` with the children of `path`'s parent changed at the path's last index.
    private func edited(_ node: ViewNode, _ path: [Int], _ change: (inout [ViewNode], Int) -> Void) -> ViewNode {
        replaced(node, Array(path.dropLast())) { parent in
            guard case .element(let tag, let key, let attributes, let events, var kids) = parent, let at = path.last
            else { fatalError("no list of children at \(path)") }
            change(&kids, at)
            return .element(tag: tag, key: key, attributes: attributes, events: events, kids: kids)
        }
    }
}
