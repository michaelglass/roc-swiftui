/// The phone's clock, as the generic host asks it (`TreeApp.perform`) for today. The live one is
/// `LiveDates`; tests hand a fake.
@MainActor
protocol DatesService {
    /// Today's Gregorian year, month and day where the person is.
    func today() -> Dates.Parts
}
