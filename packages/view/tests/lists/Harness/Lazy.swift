// A screen of lazy parts (`View.lazy`), each in a group that is one too, through random turns: it shows what a
// screen drawn anew does, and only the parts whose data moved are drawn.
import Foundation

/// The fixture platform's hosted functions.
enum RocHosted: RocHostedFunctions {
    /// Whether a part that is kept is drawn all the same, to check it. The test runs on one thread.
    nonisolated(unsafe) static var checking = false

    static func sameMemory(_ one: RocBox, _ other: RocBox) -> Roc_SameMemoryResult {
        let kept = checking ? SameMemoryResult.Told.keptAndChecked : .kept
        let told = LazyParts.same(one, other) ? kept : .moved
        return Roc_SameMemoryResult(one: one, other: other, told: told.makeRoc())
    }
}

/// A group of rows as Roc has it: its key, and its rows' codes, whose keys differ.
struct Group {
    /// The group's key.
    let key: UInt64
    /// Its rows.
    var codes: [UInt64]
}

/// What is wrong with a screen after some of `turns` random turns, or nil.
@MainActor
func wrongParts(_ turns: Int, _ random: inout Seeded) -> String? {
    func code(_ key: Int) -> UInt64 { UInt64(key) * 100 + .random(in: 0..<30, using: &random) }
    var groups = [Group(key: 1, codes: [code(1), code(2)])]
    var parts = Roc.partsStart(groups[0].codes)
    var views = RocViews()
    views.apply(ViewPatch.parse(parts.patches), in: .top)
    guard parts.drawings == 3 else { return "\(parts.drawings) parts were drawn at first" }
    for turn in 0..<turns {
        let at = Int.random(in: 0...groups.count, using: &random)
        let drawn: Int
        let change: Event
        switch Int.random(in: 0..<5, using: &random) {
        case 0 where at < groups.count:
            let to = Int.random(in: 0..<groups.count, using: &random)
            change = .moved(at: UInt64(at), to: UInt64(to))
            groups.insert(groups.remove(at: at), at: to)
            drawn = 0
        case 1 where at < groups.count:
            change = .gone(at: UInt64(at))
            groups.remove(at: at)
            drawn = 0
        case 2 where at < groups.count:
            // Its other rows are the same data in a new list.
            let new = code(groups[at].codes.count + 1)
            change = .grown(at: UInt64(at), code: new)
            groups[at].codes.append(new)
            drawn = 2
        case 3:
            let codes = (0..<Int.random(in: 0...4, using: &random)).map { code($0 + 1) }
            change = .come(at: UInt64(at), codes: codes, key: UInt64(turn + 2))
            groups.insert(Group(key: UInt64(turn + 2), codes: codes), at: at)
            drawn = 1 + codes.count
        default:
            change = .counted
            drawn = 0
        }
        let before = parts.drawings
        parts = Roc.partsTurn(parts.held.pointer, change)
        views.apply(ViewPatch.parse(parts.patches), in: .top)
        let anew = Roc.partsAnew(parts.held.pointer)
        guard let root = views.viewRoots[.top], held(views, root) == shown([ViewPatch.parse(anew.mount)]) else {
            return "turn \(turn), \(change): the screen is not what one drawn anew is"
        }
        guard parts.drawings == before + UInt64(drawn) else {
            return "turn \(turn), \(change): \(parts.drawings - before) parts drawn, not \(drawn)"
        }
    }
    Roc.partsDrop(parts.held.pointer)
    return nil
}

/// The instructions of a turn that changes only the count beside a lazy part of `count` rows.
@MainActor
func workBeside(_ count: Int) -> Double {
    var held = Roc.partsStart((1...count).map { UInt64($0 * 100 + $0 % 30) }).held
    let took = taken { held = Roc.partsTurn(held.pointer, .counted).held }
    Roc.partsDrop(held.pointer)
    return took
}
