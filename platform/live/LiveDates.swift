// Today's date off the phone's clock. Foundation only, so the Mac harness reads dates through it.
import Foundation

/// The phone's clock and time zone.
@MainActor
final class LiveDates: DatesService {
    /// Today in the time zone the phone is in now.
    func today() -> Dates.Parts {
        Self.parts(of: Date(), in: .autoupdatingCurrent)
    }

    /// The date it is at `instant` in `zone`: Gregorian, though the phone may show another calendar
    /// (a Buddhist one's year is 543 more).
    static func parts(of instant: Date, in zone: TimeZone) -> Dates.Parts {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        return Dates.Parts(
            day: Int64(calendar.component(.day, from: instant)),
            month: Int64(calendar.component(.month, from: instant)),
            year: Int64(calendar.component(.year, from: instant)))
    }
}
