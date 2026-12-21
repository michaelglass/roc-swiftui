// Storage for tests: names and their bytes in memory. A save can be made slow, to see that the
// host does not let a later one pass it, or fail; each load and save is noted as it finishes.

@MainActor
final class FakeStorage: StorageService {
    /// What is kept, by name.
    var kept: [String: [UInt8]] = [:]
    /// Why each save fails, when they do.
    var refusal: String?
    /// How many turns of the main actor the next saves take, one each; then none.
    var delays: [Int] = []
    /// What finished, in order: `load count`, `save count 1`.
    private(set) var finished: [String] = []

    func load(_ name: String) async -> Storage.Loaded {
        finished.append("load \(name)")
        return kept[name].map { .loaded($0) } ?? .nothingSaved
    }

    func save(_ bytes: [UInt8], as name: String) async -> Storage.Saved {
        let delay = delays.isEmpty ? 0 : delays.removeFirst()
        for _ in 0..<delay { await Task.yield() }
        finished.append("save \(name) \(String(decoding: bytes, as: UTF8.self))")
        if let refusal { return .unsaved(refusal) }
        kept[name] = bytes
        return .saved
    }
}
