// The view Roc drew, node by node: the views each slot's patches build (packages/view's patch
// format), one at the top and each other in the slot element a view holds for it: the host's
// mirror of what a browser's DOM would hold. `RocElement` reads it, and the view keeps what each
// element was read as until the element, or something in it, changes: a long list's rows are not
// read again on every keystroke in one of its sheets.

/// An app's slots: where its pages drawn as plain data are drawn, each named as Roc's `Draw.slot`
/// names it (its `ui-view-slot`'s `slot` attribute), one of them at the top of the view and each
/// other in the slot element a view holds for it. The app gives its own closed set by name, as
/// `typealias AppSlot = …` (as it gives `ClockWords.of`): the host knows a slot only as one of
/// the app's, so no route can name a slot the app does not have.
protocol ViewSlots: RawRepresentable<String>, Hashable, Sendable {
    /// The slot whose view is at the top.
    static var top: Self { get }
}

/// Where an event goes: a slot, a node of the view drawn in it (an id the view's patches gave it,
/// reused once freed), the event's name, and the node's life. The handler stays in Roc: the
/// event is heard at the node's path in the view Roc drew last in the slot.
struct Route: Hashable, Sendable {
    /// The slot whose view the node is in.
    let slot: AppSlot
    /// The node's id.
    let node: UInt32
    /// The event's name, as the view names it (`action`, `input`).
    let event: String
    /// Which of the nodes given this id the node is, so a route to a node gone never reaches the next.
    let life: UInt32
}

/// A tap's payload: no modifier flags, no link. A button's tap is SwiftUI's `action` on the wire.
let tapPayload: [UInt8] = [0, 0]

/// The views Roc drew, one per slot, node by node, and what each element was read as.
struct RocViews {
    /// A node's name: a node of a view drawn in a slot, by the id the view's patches gave it.
    enum Key: Hashable, Sendable {
        /// A node by the id its view's patches gave it.
        case view(UInt32)
    }

    /// Where a slot's view is placed: at the top of the view (the root's), or inside the slot
    /// element another view holds for it (each page's, in the root's view).
    enum Place: Hashable, Sendable {
        /// At the top of the view.
        case top
        /// Inside the slot element with this key.
        case inside(Key)
    }

    /// An element: its name, its attributes, what it holds and the events it listens for.
    struct Element: Equatable, Sendable {
        /// The element's tag.
        let name: String
        /// Its attributes, by name.
        var attributes: [String: String]
        /// What it holds, in order.
        var children: [Key]
        /// The events listened for, by type.
        var events: [String: Route]
    }

    /// A node of a view: an element, or a text.
    enum Node: Equatable, Sendable {
        /// An element.
        case element(Element)
        /// A text node's words.
        case text(String)
    }

    /// Every node of every view drawn, by key.
    private(set) var nodes: [Key: Node] = [:]
    private var parents: [Key: Key] = [:]

    // MARK: Views drawn as plain data

    /// The element name of a slot a view is drawn in.
    static let slotName = "ui-view-slot"
    /// The attribute that holds a slot's name.
    static let slotAttribute = "slot"
    /// Where each slot drawn now places its view: the root's at the top, always; each page's in
    /// the root's view, while the root's view holds its slot.
    private(set) var slots: [AppSlot: Place] = [AppSlot.top: .top]
    /// The root of the view drawn in each slot that holds one.
    private(set) var viewRoots: [AppSlot: Key] = [:]
    /// The life of the latest node given each id; kept when the node goes, so the id's next
    /// node has the next life.
    private var viewLives: [UInt32: UInt32] = [:]
    /// Node ids freed, reused before new ones.
    private var freeNodeIDs: [UInt32] = []
    /// The next node id never given.
    private var nextNodeID: UInt32 = 0
    /// What each element was read as, kept until it or something in it changes. An element can
    /// be kept while an element it holds is not, as a tab bar holds its tabs (read with it,
    /// never kept apart), so a change forgets every element it is in, up to the root.
    private var parsed: [Key: RocElement] = [:]
    #if DEBUG
        /// Every element read, in order (each after what it holds), for the tests to count.
        private(set) var parses: [Key] = []
    #endif

    /// What element `key` shows: as it was last read, unless it or something in it changed.
    mutating func element(of key: Key) -> RocElement {
        if let kept = parsed[key] { return kept }
        guard case .element(let element) = nodes[key] else { Self.fatal("\(key) is not an element") }
        let shown = parse(element)
        parsed[key] = shown
        #if DEBUG
            parses.append(key)
        #endif
        return shown
    }

    /// `key` changed: forget what it and every element it is in were read as.
    private mutating func changed(_ key: Key) {
        var at: Key? = key
        while let node = at {
            parsed[node] = nil
            at = parents[node]
        }
    }

    // MARK: Nodes

    private mutating func append(_ key: Key, to parent: Key) {
        updateElement(parent) { $0.children.append(key) }
        parents[key] = parent
    }

    /// Takes the child of `parent` at `index` out, and forgets it and everything in it.
    private mutating func remove(_ index: Int, of parent: Key) {
        var out: Key?
        updateElement(parent) { element in
            if element.children.indices.contains(index) { out = element.children.remove(at: index) }
        }
        guard let out else { Self.fatal("a view patch removing past the end of \(parent)") }
        parents[out] = nil
        forget(out)
    }

    private mutating func forget(_ key: Key) {
        guard let node = nodes.removeValue(forKey: key) else { Self.fatal("\(key) is not there") }
        parsed[key] = nil
        if let slot = slots.first(where: { $0.value == .inside(key) })?.key { slots[slot] = nil }
        if let slot = viewRoots.first(where: { $0.value == key })?.key { viewRoots[slot] = nil }
        if case .view(let id) = key { freeNodeIDs.append(id) }
        if case .element(let element) = node {
            for child in element.children {
                parents[child] = nil
                forget(child)
            }
        }
    }

    private mutating func setText(_ key: Key, _ text: String) {
        guard case .text = nodes[key] else { Self.fatal("text for \(key), which is not a text node") }
        nodes[key] = .text(text)
        changed(key)
    }

    /// `key` is the slot Roc names `name`: a boundary, read once into one of the app's slots.
    private mutating func claim(_ key: Key, as name: String) {
        guard let slot = AppSlot(rawValue: name) else {
            Self.fatal("a slot named \(name), which the app does not have")
        }
        if let other = slots[slot], other != .inside(key) {
            Self.fatal("two slots for \(slot): \(other) and \(key)")
        }
        slots[slot] = .inside(key)
    }

    private mutating func updateElement(_ key: Key, _ change: (inout Element) -> Void) {
        guard case .element(var element) = nodes[key] else { Self.fatal("\(key) is not an element") }
        // Its node lets go of it first, so a long list of children is changed in place, not copied.
        nodes[key] = .text("")
        change(&element)
        nodes[key] = .element(element)
        changed(key)
    }

    /// Stops the app: the views broke the patches' contract, as `what` says.
    static func fatal(_ what: String) -> Never {
        fatalError("Roc's view: \(what)")
    }
}

// MARK: Views drawn as plain data

extension RocViews {
    /// Where `route` goes now: its node's path from its view's root, if that node is still
    /// there in the route's life, in the view drawn in the route's slot.
    func reach(_ route: Route) -> [Int]? {
        let key = Key.view(route.node)
        guard nodes[key] != nil, viewLives[route.node] == route.life, let top = viewRoots[route.slot] else {
            return nil
        }
        var path: [Int] = []
        var at = key
        while at != top {
            guard let parent = parents[at] else { return nil }
            guard case .element(let element) = nodes[parent], let index = element.children.firstIndex(of: at) else {
                Self.fatal("\(at) is not a child of \(parent)")
            }
            path.append(index)
            at = parent
        }
        return path.reversed()
    }

    /// The view in the slot named `target` changed by `patches`, in order.
    mutating func apply(_ patches: [ViewPatch], in target: AppSlot) {
        guard let place = slots[target] else { Self.fatal("view patches with no \(target) slot to draw them in") }
        for patch in patches {
            switch patch {
            case .mount(let subtree):
                guard viewRoots[target] == nil else { Self.fatal("a view mounted in a slot that holds one") }
                let root = make(subtree, in: target)
                if case .inside(let slot) = place { append(root, to: slot) }
                viewRoots[target] = root
            case .insert(let path, let subtree):
                let (parent, index) = parentOf(path, in: target)
                let made = make(subtree, in: target)
                updateElement(parent) { $0.children.insert(made, at: index) }
                parents[made] = parent
            case .remove(let path):
                let (parent, index) = parentOf(path, in: target)
                remove(index, of: parent)
            case .order(let path, let from):
                let (parent, index) = parentOf(path, in: target)
                updateElement(parent) { $0.children.reorder(from: index, from) }
            case .replace(let path, let subtree) where path.isEmpty:
                // The view's root replaced: the new view is placed where the old one was.
                guard let old = viewRoots[target] else { Self.fatal("a view patch with no view in \(target)") }
                if case .inside(let slot) = place {
                    updateElement(slot) { $0.children.removeAll { $0 == old } }
                }
                parents[old] = nil
                forget(old)
                let made = make(subtree, in: target)
                if case .inside(let slot) = place { append(made, to: slot) }
                viewRoots[target] = made
            case .replace(let path, let subtree):
                let (parent, index) = parentOf(path, in: target)
                remove(index, of: parent)
                let made = make(subtree, in: target)
                updateElement(parent) { $0.children.insert(made, at: index) }
                parents[made] = parent
            case .setAttribute(let path, let name, let value):
                updateElement(node(at: path, in: target)) { $0.attributes[name] = value }
            case .removeAttribute(let path, let name):
                updateElement(node(at: path, in: target)) { $0.attributes[name] = nil }
            case .setText(let path, let text):
                setText(node(at: path, in: target), text)
            case .setEvents(let path, let events):
                let key = node(at: path, in: target)
                guard case .view(let id) = key, let life = viewLives[id] else { Self.fatal("events of \(key)") }
                updateElement(key) { element in
                    element.events = Dictionary(
                        uniqueKeysWithValues: events.map {
                            ($0, Route(slot: target, node: id, event: $0, life: life))
                        })
                }
            }
        }
    }

    /// The node at `path` from the root of the view in `slot`.
    private func node(at path: [Int], in slot: AppSlot) -> Key {
        guard let root = viewRoots[slot] else { Self.fatal("a view patch with no view in \(slot)") }
        var at = root
        for index in path {
            guard case .element(let element) = nodes[at], element.children.indices.contains(index) else {
                Self.fatal("a view patch's path \(path) past \(at)")
            }
            at = element.children[index]
        }
        return at
    }

    /// The parent of the node `path` names, and its index there (which may be one past the end).
    private func parentOf(_ path: [Int], in slot: AppSlot) -> (Key, Int) {
        guard let last = path.last else { Self.fatal("a view patch inserting at the root") }
        let parent = node(at: Array(path.dropLast()), in: slot)
        guard case .element(let element) = nodes[parent], last <= element.children.count else {
            Self.fatal("a view patch inserting past the end of \(parent)")
        }
        return (parent, last)
    }

    /// The nodes of `subtree`, made with fresh view ids, their events routed to `slot`: its
    /// root's key.
    private mutating func make(_ subtree: ViewNode, in slot: AppSlot) -> Key {
        let id =
            freeNodeIDs.popLast()
            ?? {
                defer { nextNodeID += 1 }
                return nextNodeID
            }()
        viewLives[id] = viewLives[id].map { $0 + 1 } ?? 0
        let key = Key.view(id)
        switch subtree {
        case .text(let text):
            nodes[key] = .text(text)
        case .element(let tag, _, let attributes, let events, let kids):
            let life = viewLives[id] ?? 0
            let children = kids.map { make($0, in: slot) }
            nodes[key] = .element(
                Element(
                    name: tag, attributes: Dictionary(attributes, uniquingKeysWith: { _, last in last }),
                    children: children,
                    events: Dictionary(
                        uniqueKeysWithValues: events.map {
                            ($0, Route(slot: slot, node: id, event: $0, life: life))
                        })))
            for child in children { parents[child] = key }
            if tag == Self.slotName, let name = attributes.first(where: { $0.0 == Self.slotAttribute })?.1 {
                claim(key, as: name)
            }
        }
        return key
    }
}

#if DEBUG
    extension RocViews {
        /// The view drawn in the slot named `target`, as a patch would carry it (keys, which `RocViews` does not
        /// keep, left empty; another slot in it as its view has it, holding nothing), for the
        /// tests.
        func slotSubtree(_ target: AppSlot) -> ViewNode? {
            viewRoots[target].map(subtree)
        }

        private func subtree(_ key: Key) -> ViewNode {
            switch nodes[key] {
            case .text(let text): return .text(text)
            case .element(let element):
                return .element(
                    tag: element.name, key: "",
                    attributes: element.attributes.sorted { $0.key < $1.key }.map { ($0.key, $0.value) },
                    events: element.events.keys.sorted(),
                    kids: element.name == Self.slotName ? [] : element.children.map(subtree))
            case .none: Self.fatal("\(key) is not there")
            }
        }
    }
#endif
