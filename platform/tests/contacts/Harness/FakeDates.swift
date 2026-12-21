// The phone's clock for tests: the day the test says it is, and how often it was asked.

@MainActor
final class FakeDates: DatesService {
    /// What today is.
    var parts: Dates.Parts
    private(set) var asks = 0

    init(year: Int64 = 2026, month: Int64 = 12, day: Int64 = 31) {
        parts = Dates.Parts(day: day, month: month, year: year)
    }

    func today() -> Dates.Parts {
        asks += 1
        return parts
    }
}
