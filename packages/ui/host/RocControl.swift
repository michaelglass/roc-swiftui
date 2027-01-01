import SwiftUI

/// A SwiftUI control, or modifier, with a Swift file of its own (packages/ui/controls), compiled only into an app whose Roc
/// names its tag (scripts/controls.sh): its looks and values, parsed once from its element.
protocol RocControl: Equatable, Sendable {
    /// Its element's name in Roc's view, `roc-swiftui-control(slider)`: scripts/controls.sh looks for it.
    static var tag: String { get }

    /// Its parse; a fatal error for anything `Controls.roc` does not send.
    init(reading read: inout Attributes)

    associatedtype Shown: View

    /// SwiftUI's view of it, holding `children`; `send` takes a change to its route.
    @MainActor func shown(_ children: RocChildren, send: @escaping @MainActor (Route, String) -> Void) -> Shown
}

/// What a control holds, drawn in order. A modifier's first is the view it is of.
struct RocChildren: View {
    let children: [RocChild]
    let event: @MainActor (Route, [UInt8]) -> Void
    /// Whether they are a level of their own, as a popover's are, which presents its own sheets.
    var isLevel = false

    /// The view a modifier is of.
    var first: RocChildren { RocChildren(children: Array(children.prefix(1)), event: event) }
    /// What else a modifier holds: a popover's views.
    var rest: RocChildren { RocChildren(children: Array(children.dropFirst()), event: event, isLevel: true) }

    var body: some View {
        // Its sheets come up from behind one of its views; what is several views, or a sheet, has no one behind.
        let presenter = isLevel ? children.first { !$0.isSheet && !$0.isSeveral } : nil
        ForEach(children) { child in
            if child.id == presenter?.id {
                Alone(child: child, sheets: children, event: event)
            } else {
                RocElementView(child: child, event: event)
            }
        }
        if isLevel, presenter == nil, !children.isEmpty { SheetPresenter(sheets: children, event: event) }
    }
}

/// Any control, compared by what it is and what it holds.
struct AnyRocControl: Equatable, Sendable {
    let control: any RocControl
    /// Whether what it holds is folded away: a group not expanded.
    let isClosed: Bool

    static func == (a: AnyRocControl, b: AnyRocControl) -> Bool { a.control.same(as: b.control) }

    /// Whether it is of the first view it holds.
    var isModifier: Bool { type(of: control).tag.hasPrefix("roc-swiftui-modifier(") }

    /// Whether it is as many views to SwiftUI as it holds.
    var isSeveral: Bool {
        ["roc-swiftui-control(group)", "roc-swiftui-control(section)", "roc-swiftui-control(grid-row)"]
            .contains(type(of: control).tag)
    }
}

extension RocControl {
    fileprivate func same(as other: any RocControl) -> Bool { (other as? Self) == self }

    /// Its view, whatever its type.
    @MainActor
    func any(_ children: RocChildren, send: @escaping @MainActor (Route, String) -> Void) -> AnyView {
        AnyView(shown(children, send: send))
    }
}

extension Attributes {
    /// The attribute `name`: a number, as Roc writes an `F64`. SwiftUI draws what it can of an infinite one; one that
    /// is no number (0 divided by 0) is 0, since a layout of it never ends.
    mutating func double(_ name: String) -> Double {
        let value = string(name)
        guard let number = Double(value) else { wrong(name, value) }
        return number.isNaN ? 0 : number
    }

    /// The attribute `name` as `read` reads it, or `nil` when the app leaves it to SwiftUI.
    mutating func option<Value>(_ name: String, _ read: (inout Attributes) -> Value) -> Value? {
        has(name) ? read(&self) : nil
    }

    /// The attribute `name`: `true` or `false`.
    mutating func flag(_ name: String) -> Bool { (word(name) as RocFlag) == .on }

    /// The attribute `name`: an address the app wrote, which must be one.
    mutating func address(_ name: String) -> URL {
        let value = string(name)
        guard let address = URL(string: value) else { wrong(name, value) }
        return address
    }

    /// The attribute `name`: two numbers. A range that ends before it starts, as one of no items does, ends there, and
    /// one without an end goes as far as a slider can count.
    mutating func range(_ name: String) -> ClosedRange<Double> {
        let value = string(name)
        let ends = value.split(separator: " ").compactMap { Double($0) }
        guard ends.count == 2 else { wrong(name, value) }
        // Half the largest number there is, so that the distance between the two is a number too.
        let far = Double.greatestFiniteMagnitude / 2
        func near(_ end: Double) -> Double { end.isNaN ? 0 : min(max(end, -far), far) }
        let from = near(ends[0])
        return from...max(from, near(ends[1]))
    }

    /// The attribute `name`: how many. Fewer than none is none: SwiftUI stops the app at a negative count of columns.
    mutating func whole(_ name: String) -> Int {
        let value = string(name)
        guard let number = Int(value) else { wrong(name, value) }
        return max(0, number)
    }

    /// The attribute `name`: colours, a space between two.
    mutating func colors(_ name: String) -> [RocColor] { words(name) { Self.color($0) } }

    /// The attribute `name`: a grid's columns or rows.
    mutating func tracks(_ name: String) -> [RocTrack] { words(name, RocTrack.init(word:)) }

    /// The attribute `name`: days of the calendar.
    mutating func days(_ name: String) -> [RocDay] { words(name, RocDay.init(word:)) }

    /// The attribute `name`: what to choose from, each with the end of its line.
    mutating func choices(_ name: String) -> [String] {
        string(name).components(separatedBy: "\n").dropLast()
    }

    private mutating func words<Value>(_ name: String, _ read: (String) -> Value?) -> [Value] {
        let value = string(name)
        return value.split(separator: " ").map { word in
            guard let read = read(String(word)) else { wrong(name, value) }
            return read
        }
    }
}

extension Double {
    /// Itself as a slider's step through `range`, if it is one: SwiftUI stops the app at any other, and at more
    /// steps than it has memory for.
    func step(in range: ClosedRange<Double>) -> Double? {
        let length = range.upperBound - range.lowerBound
        return self > 0 && self <= length && length / self <= 1_000_000 ? self : nil
    }
}

/// A column of a grid, or a row.
enum RocTrack: Equatable, Sendable {
    case flexible
    case fixed(Double)
    case adaptive(Double)

    /// As `ControlWords.tracks` writes it.
    init?(word: String) {
        let parts = word.split(separator: ":")
        switch (parts.first, parts.dropFirst().first.flatMap { Double($0) }) {
        case ("flexible", nil): self = .flexible
        case ("fixed", let points?): self = .fixed(points)
        case ("adaptive", let points?): self = .adaptive(points)
        default: return nil
        }
    }

    var item: GridItem {
        switch self {
        case .flexible: GridItem(.flexible())
        case .fixed(let points): GridItem(.fixed(points))
        case .adaptive(let points): GridItem(.adaptive(minimum: points))
        }
    }
}

/// A day, by the calendar Roc counts in (1 January 2026), whichever the phone is set to.
struct RocDay: Hashable, Comparable, Sendable {
    let year: Int
    let month: Int
    let day: Int

    /// As `ControlWords.days` writes it: `2026-12-31`.
    init?(word: String) {
        let parts = word.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        (year, month, day) = (parts[0], parts[1], parts[2])
    }

    /// A day of SwiftUI's, which counts in the phone's `calendar`, if it says which.
    init?(_ parts: DateComponents, in calendar: Calendar) {
        guard let date = calendar.date(from: parts) else { return nil }
        let day = Self.gregorian(like: calendar).dateComponents([.year, .month, .day], from: date)
        guard let year = day.year, let month = day.month, let day = day.day else { return nil }
        (self.year, self.month, self.day) = (year, month, day)
    }

    /// As the phone's `calendar` says it, in the parts SwiftUI compares a day with its own by; none for a day there is not.
    func components(in calendar: Calendar) -> DateComponents? {
        let gregorian = Self.gregorian(like: calendar)
        let asked = DateComponents(year: year, month: month, day: day, hour: 12)
        guard asked.isValidDate(in: gregorian), let date = gregorian.date(from: asked) else { return nil }
        let parts = calendar.dateComponents([.era, .year, .month, .day], from: date)
        var day = DateComponents(
            calendar: calendar, era: parts.era, year: parts.year, month: parts.month, day: parts.day)
        // A month put in between two, which the Chinese calendar gives the number of the one before.
        if parts.isLeapMonth == true { day.isLeapMonth = true }
        return day
    }

    private static func gregorian(like calendar: Calendar) -> Calendar {
        var gregorian = Calendar(identifier: .gregorian)
        gregorian.timeZone = calendar.timeZone
        return gregorian
    }

    static func < (a: RocDay, b: RocDay) -> Bool { (a.year, a.month, a.day) < (b.year, b.month, b.day) }

    static func words(_ days: [RocDay]) -> String {
        days.map { "\($0.year)-\($0.month)-\($0.day)" }.joined(separator: " ")
    }
}

extension ClosedRange<Double> {
    /// Unix seconds as dates, within those a calendar counts.
    var dates: ClosedRange<Date> {
        func near(_ seconds: Double) -> Date {
            Swift.min(Swift.max(Date(timeIntervalSince1970: seconds), .distantPast), .distantFuture)
        }
        return near(lowerBound)...near(upperBound)
    }
}

extension Binding where Value == Double {
    /// Unix seconds as a date.
    var date: Binding<Date> {
        Binding<Date>(
            get: { Date(timeIntervalSince1970: wrappedValue) }, set: { wrappedValue = $0.timeIntervalSince1970 })
    }
}

extension Binding where Value == [RocDay] {
    /// The days as SwiftUI binds them, a set.
    var swiftUI: Binding<Set<DateComponents>> {
        Binding<Set<DateComponents>>(
            get: { Set(wrappedValue.compactMap { $0.components(in: .current) }) },
            set: { wrappedValue = $0.compactMap { RocDay($0, in: .current) }.sorted() })
    }
}

extension Binding where Value == RocColor {
    /// The colour as SwiftUI binds it. One the person picks is the same in light and dark.
    var swiftUI: Binding<Color> {
        Binding<Color>(get: { wrappedValue.color }, set: { wrappedValue = RocColor(picked: $0) })
    }
}

extension RocColor {
    init(picked color: Color) {
        let parts = color.resolve(in: EnvironmentValues())
        func byte(_ part: Float) -> UInt32 { UInt32((min(max(part, 0), 1) * 255).rounded()) }
        let hex = byte(parts.red) << 16 | byte(parts.green) << 8 | byte(parts.blue)
        // One made see-through keeps its colour, as 1 % of it, so that it is still there when made solid again.
        let share = hex == 0 ? UInt32((parts.opacity * 100).rounded()) : max(1, UInt32((parts.opacity * 100).rounded()))
        if share == 0 {
            self = .clear
        } else if let opacity = Percent(percent: share) {
            self = .translucent(light: hex, dark: hex, opacity: opacity)
        } else {
            self = .adaptive(light: hex, dark: hex)
        }
    }

    /// A picked colour as `ControlWords.colour_from` reads it.
    var word: String {
        func digits(_ hex: UInt32) -> String {
            let text = String(hex, radix: 16)
            return String(repeating: "0", count: 6 - text.count) + text
        }
        switch self {
        case .label, .clear: return "clear"
        case .adaptive(let light, _): return digits(light)
        case .translucent(let light, _, let opacity): return "\(digits(light)):\(opacity.percent)"
        }
    }
}
