// How the work grows with a list: one change to a list, then to one four times as long, and the
// processor instructions each part of a turn takes. Instructions, unlike time, are nearly the same
// however busy the Mac is.
import Foundation

/// The instructions this process has run so far.
func instructions() -> UInt64 {
    var usage = rusage_info_v4()
    let read = withUnsafeMutablePointer(to: &usage) { at in
        at.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) { proc_pid_rusage(getpid(), RUSAGE_INFO_V4, $0) }
    }
    guard read == 0 else { fatalError("the instructions run cannot be read") }
    return usage.ri_instructions
}

/// The instructions `work` takes: the least of three runs, so that a page first touched is not counted.
@MainActor
func taken(_ work: () -> Void) -> Double {
    let runs = (0..<3).map { _ in
        let before = instructions()
        work()
        return instructions() - before
    }
    return Double(runs.min() ?? 0)
}

/// A change to a list of rows.
struct Change {
    /// What it is, as a test's line says it.
    let name: String
    /// The list after it.
    let made: ([Row]) -> [Row]
}

@MainActor let changes = [
    Change(name: "a row's words change") { rows in
        var rows = rows
        rows[rows.count / 2].look += 1
        return rows
    },
    Change(name: "a row goes from the end to the front") { $0.suffix(1) + $0.dropLast() },
    Change(name: "the rows turn round") { $0.reversed() },
    Change(name: "every other row goes") { rows in rows.enumerated().filter { $0.offset % 2 == 0 }.map(\.element) },
    Change(name: "every row is another") { rows in rows.map { Row(key: $0.key + 1_000_000, look: $0.look) } },
]

/// The instructions each part of a turn takes when `change` is made to `count` rows.
@MainActor
func work(_ change: Change, _ count: Int) -> [(part: String, instructions: Double)] {
    let old = (1...count).map { Row(key: UInt64($0), look: UInt64($0 % 30)) }
    let new = change.made(old)
    var pair = roc_pair(codes(old), codes(new))
    defer { roc_pair_drop(pair) }
    let roc = taken { roc_pair_drop(roc_pair(codes(old), codes(new))) }
    var out = [UInt8](repeating: 0, count: 1 << 24)
    let c = taken {
        var counts = ViewDiffCounts()
        let written = withUnsafePointer(to: &pair.old) { a in
            withUnsafePointer(to: &pair.new) { b in view_diff(a, b, &out, out.count, &counts) }
        }
        precondition((0...out.count).contains(written))
    }
    let bytes = pair.patches.bytes
    let read = taken { _ = ViewPatch.parse(bytes) }
    let patches = ViewPatch.parse(bytes)
    var before = RocViews()
    before.apply(ViewPatch.parse(pair.old_mount.bytes), in: .top)
    let applied = taken {
        var views = before
        views.apply(patches, in: .top)
    }
    return [
        ("drawing and comparing in Roc", roc), ("comparing in C", c), ("reading the patches", read),
        ("applying the patches", applied),
    ]
}

/// Whether each part's work grows in step with the list for every change: four times the rows take
/// about four times the instructions, where comparing each row with every other takes sixteen.
@MainActor
func growsInStep() -> Bool {
    var inStep = true
    for change in changes {
        let short = work(change, 500)
        let long = work(change, 2000)
        for (a, b) in zip(short, long) where b.instructions > max(a.instructions, 1e6) * 6 {
            let times = String(format: "%.1f", b.instructions / a.instructions)
            print("FAIL \(change.name): four times the rows, \(times) times the work \(a.part)")
            inStep = false
        }
    }
    return inStep
}
