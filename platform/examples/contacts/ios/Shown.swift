// The screen as the patches leave it, kept as a tree of nodes, so the run (and the example's
// test) can read what shows: every text, in order. The contacts example draws no view.

@MainActor
final class Shown {
    /// The tree on the screen, none before the first mount.
    private(set) var root: TreeSubtree?

    /// Applies one turn's patches, in order.
    func apply(_ bytes: [UInt8]) {
        for patch in TreePatch.parse(bytes) {
            switch patch {
            case .mount(let tree): root = tree
            case .insert(let path, let tree): root = root.map { edited($0, path, inserting: tree) }
            case .remove(let path): root = root.map { edited($0, path, inserting: nil) }
            case .replace(let path, let tree): root = root.map { replaced($0, path) { _ in tree } }
            case .setText(let path, let words): root = root.map { replaced($0, path) { _ in .text(words) } }
            case .setAttribute, .removeAttribute, .setEvents: break
            }
        }
    }

    /// Every text on the screen, in order.
    var texts: [String] { root.map(Self.texts) ?? [] }

    private static func texts(_ node: TreeSubtree) -> [String] {
        switch node {
        case .text(let words): [words]
        case .element(_, _, _, _, let kids): kids.flatMap(texts)
        }
    }

    private func replaced(_ node: TreeSubtree, _ path: [Int], _ change: (TreeSubtree) -> TreeSubtree) -> TreeSubtree {
        guard let first = path.first else { return change(node) }
        guard case .element(let tag, let key, let attributes, let events, var kids) = node else {
            fatalError("a patch reaches into a text at \(path)")
        }
        kids[first] = replaced(kids[first], Array(path.dropFirst()), change)
        return .element(tag: tag, key: key, attributes: attributes, events: events, kids: kids)
    }

    /// The node at `path`'s parent, with a child inserted at the path's last index, or removed.
    private func edited(_ node: TreeSubtree, _ path: [Int], inserting child: TreeSubtree?) -> TreeSubtree {
        replaced(node, Array(path.dropLast())) { parent in
            guard case .element(let tag, let key, let attributes, let events, var kids) = parent, let at = path.last
            else { fatalError("an insert or remove at \(path)") }
            if let child { kids.insert(child, at: at) } else { kids.remove(at: at) }
            return .element(tag: tag, key: key, attributes: attributes, events: events, kids: kids)
        }
    }
}
