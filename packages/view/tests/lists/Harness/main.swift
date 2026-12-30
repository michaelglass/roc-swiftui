// Random lists, each made into another: Roc's patches and the C diff's are the same bytes, the host's
// nodes with them applied are the new view's, and a row in both lists is never taken out or put in.
// The lists are the same on every run; SEED=<number> tries others. They start small, so the first
// failure is a short one.
import Foundation

/// A generator that gives the same numbers for the same seed (SplitMix64).
struct Seeded: RandomNumberGenerator {
    /// Where it is.
    var state: UInt64

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

/// A row as Roc draws it: its key (0 for none) and its look.
struct Row: CustomStringConvertible {
    /// The row's key among the rows, or 0.
    var key: UInt64
    /// Its words, the order of what it holds, and whether it hears a tap: under 100.
    var look: UInt64

    /// The row as the fixture app reads it.
    var code: UInt64 { key * 100 + look }
    var description: String { "\(key)/\(look)" }
}

/// One node as the host holds it, with everything in it, whatever ids it was given.
indirect enum Held: Equatable {
    /// An element.
    case element(String, [String: String], Set<String>, [Held])
    /// A text.
    case text(String)
}

@MainActor
func held(_ views: RocViews, _ key: RocViews.Key) -> Held {
    switch views.nodes[key] {
    case .element(let e): .element(e.name, e.attributes, Set(e.events.keys), e.children.map { held(views, $0) })
    case .text(let words): .text(words)
    case nil: fatalError("a node the host does not hold")
    }
}

/// The whole view, as the host holds it after `patches`.
@MainActor
func shown(_ patches: [[ViewPatch]]) -> Held {
    var views = RocViews()
    for turn in patches { views.apply(turn, in: .top) }
    guard let root = views.viewRoots[.top] else { fatalError("no view at the top") }
    return held(views, root)
}

/// `rows` as the fixture app takes them.
func codes(_ rows: [Row]) -> RocList { RocCore.makeArray(rows.map(\.code), as: UInt64.self, elements: .plain) { $0 } }

/// What is wrong with the patches from `old` to `new`, or nil.
@MainActor
func wrong(_ old: [Row], _ new: [Row]) -> String? {
    var pair = roc_pair(codes(old), codes(new))
    defer { roc_pair_drop(pair) }
    var counts = ViewDiffCounts()
    var out = [UInt8](repeating: 0, count: 1 << 18)
    let written = withUnsafePointer(to: &pair.old) { a in
        withUnsafePointer(to: &pair.new) { b in view_diff(a, b, &out, out.count, &counts) }
    }
    let roc = pair.patches.bytes
    guard (0...out.count).contains(written) else { return "the C diff's patches do not fit" }
    let patches = ViewPatch.parse(roc)
    guard Array(out[0..<written]) == roc else {
        return "C wrote \(ViewPatch.parse(Array(out[0..<written])))\nRoc wrote \(patches)"
    }
    let after = shown([ViewPatch.parse(pair.old_mount.bytes), patches])
    let want = shown([ViewPatch.parse(pair.new_mount.bytes)])
    guard after == want else { return "the host shows \(after)\nwant \(want)\nafter \(patches)" }
    // With every row keyed, only the rows not in both lists come and go.
    guard (old + new).allSatisfy({ $0.key != 0 }) else { return nil }
    let were = Set(old.map(\.key))
    let are = Set(new.map(\.key))
    var gone = 0
    var come = 0
    for patch in patches {
        switch patch {
        case .remove(let path) where path.count == 1: gone += 1
        case .insert(let path, _) where path.count == 1: come += 1
        case .replace(let path, _) where path.count == 1: return "a row was replaced: \(patches)"
        default: break
        }
    }
    guard gone == were.subtracting(are).count, come == are.subtracting(were).count else {
        return "\(gone) rows were taken out and \(come) put in: \(patches)"
    }
    return nil
}

/// Up to `most` rows of keys all different, some with no key when `loose`.
func rows(_ most: Int, loose: Bool, _ random: inout Seeded) -> [Row] {
    let keys = Array(1...UInt64(most + 2)).shuffled(using: &random).prefix(Int.random(in: 0...most, using: &random))
    return keys.map { key in
        Row(key: loose && Bool.random(using: &random) ? 0 : key, look: .random(in: 0..<30, using: &random))
    }
}

/// `list` as an app changes one: rows moved, taken out, put in or drawn anew.
func edited(_ list: [Row], _ random: inout Seeded) -> [Row] {
    var rows = list
    for _ in 0..<Int.random(in: 1...3, using: &random) {
        let place = Int.random(in: 0...rows.count, using: &random)
        switch Int.random(in: 0..<4, using: &random) {
        case 0 where !rows.isEmpty:
            let row = rows.remove(at: min(place, rows.count - 1))
            rows.insert(row, at: Int.random(in: 0...rows.count, using: &random))
        case 1 where !rows.isEmpty: rows.remove(at: min(place, rows.count - 1))
        case 2 where !rows.isEmpty: rows[min(place, rows.count - 1)].look += 1
        default:
            guard let free = (1...UInt64(99)).first(where: { key in !rows.contains { $0.key == key } }) else { break }
            rows.insert(Row(key: free, look: 1), at: place)
        }
    }
    return rows
}

@MainActor
func main() {
    let seed = ProcessInfo.processInfo.environment["SEED"].flatMap(UInt64.init) ?? 1
    var random = Seeded(state: seed)
    let pairs = 3000
    for i in 0..<pairs {
        let old = rows(2 + i * 28 / pairs, loose: i % 4 == 0, &random)
        let new = i % 2 == 0 ? rows(2 + i * 28 / pairs, loose: i % 4 == 0, &random) : edited(old, &random)
        if let why = wrong(old, new) {
            print("FAIL seed \(seed), lists \(i): from \(old) to \(new)\n\(why)")
            exit(1)
        }
    }
    print("ok \(pairs) random lists, each made into another: Roc and C agree, and rows in both stay")
    for i in 0..<60 {
        RocHosted.checking = i % 2 == 0
        if let why = wrongParts(i, &random) {
            print("FAIL seed \(seed), lazy screen \(i): \(why)")
            exit(1)
        }
    }
    print("ok 60 screens of lazy parts, up to 59 random turns each: only what moved is drawn")
    RocHosted.checking = false
    let (short, long) = (workBeside(500), workBeside(2000))
    guard long < short * 1.1 else {
        print("FAIL a change beside a lazy part: \(short) instructions with 500 rows, \(long) with 2000")
        exit(1)
    }
    print("ok a change beside a lazy part takes the same work however many rows are in it")
    guard growsInStep() else { exit(1) }
    print("ok the work of a turn grows in step with the list, whatever changes")
}

main()
