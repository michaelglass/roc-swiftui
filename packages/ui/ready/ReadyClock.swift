// readme: clock
/// How a clock reads: hours, minutes and seconds, as `1:02:03`.
extension ClockWords {
    /// `seconds` as hours, minutes and seconds.
    static func of(_ seconds: Int) -> String {
        let (hours, rest) = seconds.quotientAndRemainder(dividingBy: 3600)
        let (minutes, secs) = rest.quotientAndRemainder(dividingBy: 60)
        let padded = { (part: Int) in part < 10 ? "0\(part)" : "\(part)" }
        return "\(hours):\(padded(minutes)):\(padded(secs))"
    }
}
// readme: end
