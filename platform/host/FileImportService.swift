import Foundation

/// A file brought into the app, as the generic host asks for one (`TreeApp.perform`, `TreeApp.open`):
/// iOS's document picker, then what came of it; and a file opened into the app from elsewhere,
/// read. The live one is `LiveFileImport` (iOS); tests hand a fake. Picking is the permission:
/// there is no status to check and no Info.plist key.
@MainActor
protocol FileImportService {
    /// Shows the picker for one file and reads the file picked: its name and bytes, cancelled, or
    /// unreadable with why.
    func pick() async -> FileImport.Outcome
    /// Reads a file opened into the app (AirDrop, the Share sheet, Files' "Open in"): its name and
    /// bytes, or unreadable with why.
    func open(_ url: URL) async -> FileImport.Opened
}
