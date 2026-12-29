/// Which rows of a long list Roc builds for what shows.
enum LongListRows {
    /// The rows to ask Roc for when `showing` is on the screen and `built` is what Roc last drew, or
    /// nil while what is built still reaches half a screen past what shows (or the list's end).
    /// Asked for, they reach two screens past it each way.
    static func wanted(showing: Range<Int>, built: Range<Int>, count: Int) -> Range<Int>? {
        let screen = max(showing.count, 1)
        let needed = reaching(screen / 2, past: showing, count)
        if built.lowerBound <= needed.lowerBound && built.upperBound >= needed.upperBound { return nil }
        return reaching(screen * 2, past: showing, count)
    }

    /// The rows, each `height` tall, that show in a list scrolled `offset` down in `room` of height.
    static func showing(offset: Double, room: Double, height: Double, count: Int) -> Range<Int> {
        let first = min(max(Int(offset / height), 0), count)
        let end = min(max(Int(((offset + room) / height).rounded(.up)), first), count)
        return first..<end
    }

    private static func reaching(_ more: Int, past rows: Range<Int>, _ count: Int) -> Range<Int> {
        // What showed may lie past the end of a list just cut short.
        let end = min(rows.upperBound + more, count)
        return min(max(rows.lowerBound - more, 0), end)..<end
    }
}
