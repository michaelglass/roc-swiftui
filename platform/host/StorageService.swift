/// What the app keeps between launches, as the generic host asks for it (`TreeApp.perform`): bytes
/// under a name. The live one is `LiveStorage`; tests hand a fake. `TreeApp` asks one thing at a
/// time, in the order Roc asked, so a service need not order them.
@MainActor
protocol StorageService {
    /// What was last saved under `name`: nothing ever, its bytes, or unreadable with why.
    func load(_ name: String) async -> Storage.Loaded
    /// Keeps `bytes` under `name`, over what was there, whole or not at all.
    func save(_ bytes: [UInt8], as name: String) async -> Storage.Saved
}
