// Derived from Luke Boswell's roc-native-macos (https://github.com/lukewilliamboswell/roc-native-macos),
// whose Ui.roc's words it reads. Copyright © 2026 Luke Boswell. Universal Permissive License v1.0
// (UPL-1.0): see LICENSES/UPL-1.0.txt.
import Foundation

// What Roc's screens show, parsed from `RocViews` (the words of `packages/ui/roc/Ui.roc`, cut down
// from Luke Boswell's): the values the SwiftUI renderer (RocScreen.swift) draws. Only the words
// `Ui.roc` sends are read; an element, attribute, event or word the renderer does not draw is a
// fatal error: Roc and Swift disagree, and a test should have caught it. A new word is added on
// both sides.
// The view keeps each element's parse until it or something in it changes
// (`RocViews.element(of:)`).

/// An element and its node, so SwiftUI keeps each element's view's identity while Roc moves it.
struct RocChild: Identifiable, Equatable, Sendable {
    /// The node the element stands at, which keys its view.
    let id: RocViews.Key
    /// What the node shows.
    let element: RocElement
}

/// What Roc hears of a finger on a drawing, and where each goes.
struct DrawingHears: Equatable {
    /// Where a tap goes, if Roc hears it.
    let tap: Route?
    /// Where a finger held still goes, if Roc hears it: it is not a tap as well.
    let hold: Route?
}

/// An element of Roc's view, parsed: its looks, what it holds, and where its events go.
indirect enum RocElement: Equatable, Sendable {
    /// `ui-vstack`: children one above the other.
    case vstack(VStackProps, [RocChild])
    /// `ui-hstack`: children side by side.
    case hstack(HStackProps, [RocChild])
    /// `ui-box`: children in a filled, bordered, rounded box.
    case box(BoxProps, [RocChild])
    /// `ui-layered`: `front` over `behind`, which reaches the screen's edges.
    case layered(behind: RocChild, front: RocChild)
    /// `ui-scroll`: children one above the other, scrolling.
    case scroll(ScrollProps, [RocChild])
    /// `ui-text`: words, in a text's face.
    case text(TextProps, String)
    /// `ui-button`: a button with its title; a tap goes to `tap`.
    case button(ButtonProps, title: String, tap: Route)
    /// `ui-text-area`: a text area holding `text`; each edit goes to `change`.
    case textArea(TextAreaProps, text: String, change: Route)
    /// `ui-toggle`: a switch with its title, on when `isOn`; a flip goes to `change`.
    case toggle(ToggleProps, title: String, isOn: Bool, change: Route)
    /// `ui-segmented`: one choice of several; a new choice goes to `change`.
    case segmented(SegmentedProps, change: Route)
    /// `ui-spacer`: empty room, taking what its stack has left.
    case spacer(SpacerProps)
    /// A control with a Swift file of its own, and what it holds.
    case control(AnyRocControl, [RocChild])
    /// Children side by side, the whole row one control.
    case row(RowProps, [RocChild], select: Route)
    /// The root page, then the pages pushed over it, in order.
    case navigation(root: RocChild, pushed: [RocChild], back: Route)
    /// The end of a list mounted a page at a time: `shown` when it is scrolled into view.
    case more(shown: Route)
    /// A card swiped away to one side, each going to its route.
    case swipe(SwipeProps, RocChild, left: Route, right: Route, down: SwipeDown)
    /// A page slid up over the others, holding `content`.
    case sheet(SheetProps, RocChild, dismiss: Route)
    /// A question asked before something that cannot be undone, as the phone's alert.
    case alert(AlertProps, confirm: Route, cancel: Route)
    /// The day `seconds` (Unix) falls on, as the phone words it, in a text's face, alone or
    /// after words. A day is never tracked and never tested, so it carries a face, not a look.
    case day(TextFace, seconds: Int64, lead: DayLead)
    /// An SF Symbol drawn as a glyph in a text style's size. VoiceOver does not read it: Roc
    /// sends it nothing to say (a box around it, read as one sentence, says what it means).
    case symbol(SymbolProps)
    /// A clock the host keeps going, second by second, in a text's face.
    case clock(TextFace, Counting)
    /// What it holds until the second `seconds` (Unix), then nothing.
    case until(seconds: Int64, RocChild)
    /// What it holds, known to Roc's effects by a name (`ScreenMoves`).
    case named(String, RocChild)
    /// A scroll of `count` rows, of which those from `from` are built: it asks for others by `rows`.
    case longList(count: Int, from: Int, [RocChild], rows: Route)
    /// A one-line field for a decimal number: the numbers it takes, and the one it holds.
    case decimalField(DecimalFieldProps, range: FieldRange, number: FieldNumber, change: Route)
    /// A chart Swift Charts draws, days along and values up: each plot over the ones before.
    case chart(ChartProps, plots: [ChartPlot])
    /// A view of the app's own (`NativeViews`); what it says goes to `said`, if Roc hears it.
    case native(NativeProps, said: Route?)
    /// Shapes on a plan, each over the ones before; and what it hears.
    case drawing(DrawingProps, [DrawnShape], DrawingHears)
    /// The app's tabs along the bottom, Roc's chosen one showing; `above` stands over every tab.
    case tabBar(TabBarProps, above: RocChild, tabs: Chosen<TabPage>)
}

// MARK: Looks

/// A side of a frame: its natural size, all the room offered, or at least some points.
enum Length: Equatable, Sendable {
    /// `auto`: its natural size.
    case auto
    /// `fill`: all the room offered.
    case fill
    /// `fixed:` and a whole number: that many points.
    case fixed(Double)
    /// `at-least:` and a whole number: at least that many points.
    case atLeast(Double)
}

/// An element's size: its `width` and `height`.
struct Frame: Equatable, Sendable {
    /// How wide it stands.
    let width: Length
    /// How tall it stands.
    let height: Length
}

/// A colour as Ui.roc writes it.
enum RocColor: Equatable, Sendable {
    /// `label`: the phone's colour for text, dark in light appearance and light in dark.
    case label
    /// `clear`: no colour; what is behind shows through.
    case clear
    /// `0xRRGGBB` in light and in dark appearance.
    case adaptive(light: UInt32, dark: UInt32)
    /// An adaptive colour showing `opacity` of itself over what is behind it.
    case translucent(light: UInt32, dark: UInt32, opacity: Percent)
}

/// How a vertical stack lines up its children across.
enum HorizontalAlign: String, Sendable {
    /// `leading`, `center` or `fill`: at the leading edge, centred, or stretched across.
    case leading, center, fill
}

/// How a stack shares its length: by the children's own sizes, or equally.
enum Distribution: String, Sendable {
    /// `gravity`: each child at its own size.
    case gravity
    /// `fill-equally`: each child an equal share.
    case fillEqually = "fill-equally"
}

/// A text's font: a text style, which follows the reader's text size, or a fixed point size,
/// which does not (a summary's big numbers).
enum FontSize: Equatable, Sendable {
    /// A text style, at the reader's text size.
    case style(TextStyle)
    /// A fixed size in points.
    case fixed(points: Double)
}

/// Which face a text is drawn in (Ui.roc's `design`).
enum Design: String, Sendable {
    /// `proportional` (the phone's own face), `rounded` or `monospaced`.
    case proportional, rounded, monospaced
    /// The rounded face with every digit one width, so a changing number does not shift.
    case roundedMonospacedDigits = "rounded-monospaced-digits"
}

/// What a text does when it does not fit its width: keep to one line and truncate its tail,
/// wrap, or keep to one line scaled down as far as it must, never below its smallest scale.
enum Overflow: Equatable, Sendable {
    /// `truncate-tail`: one line, its tail cut short.
    case truncateTail
    /// `wrap`: as many lines as it needs.
    case wrap
    /// Scaled down to at most its share of the text's size.
    case shrink(Percent)
    /// One line as wide as its text, never cut short.
    case whole
}

/// Words written before a day (`Last: `), or the day alone.
enum DayLead: Equatable, Sendable {
    /// The day alone.
    case alone
    /// The day after these words.
    case after(String)
}

/// How a button is drawn, with the colours that drawing has.
enum Bezel: Equatable, Sendable {
    /// A capsule in `fill`, its title in `ink`, at its size.
    case pill(fill: RocColor, ink: RocColor, size: PillSize)
    /// Only the title, in `ink`.
    case borderless(ink: Ink)
    /// Only the title, a bold rounded headline in the role's tint: a sheet's last action.
    case borderlessHeadline
    /// The SF Symbol `symbol` in `ink` on a capsule of `fill`, the title hidden (VoiceOver
    /// still reads it): a stepper's minus or plus.
    case capsuleIcon(fill: RocColor, ink: RocColor, symbol: String)
    /// Only the SF Symbol `symbol`, in `ink`, filling the button's frame; the title is hidden
    /// (VoiceOver still reads it): a close button.
    case borderlessIcon(ink: RocColor, symbol: String)
}

/// A tab bar's looks: the app's tint, and the colour behind every tab's page. (The face is
/// always the rounded one: `Ui.roc` sends no other.)
struct TabBarProps: Equatable, Sendable {
    /// The app's tint, which the chosen tab is drawn in.
    let tint: RocColor
    /// The colour behind every tab's page.
    let background: RocColor
}

/// A tab: its title and SF Symbol on the tab bar, where choosing it goes, and what its page
/// shows.
struct TabPage: Equatable, Sendable {
    /// Its title on the tab bar.
    let title: String
    /// Its SF Symbol on the tab bar.
    let symbol: String
    /// Where choosing it goes.
    let select: Route
    /// What its page shows.
    let content: [RocChild]
}

/// A borderless title's colour: the tint its role gives it (red when destructive), or its own.
enum Ink: Equatable, Sendable {
    /// The tint its role gives it.
    case tint
    /// Its own colour.
    case color(RocColor)
}

/// The name UI tests find a control by.
enum TestID: Equatable, Sendable {
    /// No name: no UI test finds it.
    case untested
    /// The name UI tests find it by (`data-testid`).
    case tested(String)
}

/// What a text area shows while it is empty.
enum Placeholder: Equatable, Sendable {
    /// Nothing.
    case noPlaceholder
    /// These words.
    case shown(String)
}

/// A choice's title and what VoiceOver says for it.
struct SpokenChoice: Equatable, Sendable {
    /// The title shown.
    let title: String
    /// What VoiceOver says for it.
    let label: String
}

/// Choices in order, one of them chosen.
struct Chosen<Choice: Equatable & Sendable>: Equatable, Sendable {
    /// The choices before the chosen one, in order.
    let before: [Choice]
    /// The chosen one.
    let chosen: Choice
    /// The choices after the chosen one, in order.
    let after: [Choice]

    /// Every choice, in order.
    var all: [Choice] { before + [chosen] + after }
}

/// A chosen choice's colours, and the others'.
struct ChoiceColors: Equatable, Sendable {
    /// The chosen choice's fill.
    let chosenFill: RocColor
    /// The chosen choice's title colour.
    let chosenInk: RocColor
    /// The other choices' fill.
    let fill: RocColor
    /// The other choices' title colour.
    let ink: RocColor
}

/// A box's corners: square (a screen's background), rounded by a radius in points, or a capsule
/// (half its shorter side).
enum Radius: Equatable, Sendable {
    /// `square`: square corners.
    case square
    /// A whole number: rounded by that many points.
    case points(Double)
    /// `capsule`: rounded by half its shorter side.
    case capsule
}

/// A box's looks (`ui-box`).
struct BoxProps: Equatable, Sendable {
    /// The colour inside it.
    let fill: RocColor
    /// The line around it.
    let border: Border
    /// Its corners.
    let radius: Radius
    /// The room inside its edges.
    let padding: Insets
    /// Where it places its children across its width.
    let alignment: BoxAlign
    /// Its width and height.
    let frame: Frame
    /// What VoiceOver reads for it.
    let spoken: Spoken
    /// The name UI tests find it by.
    let testID: TestID
    /// How much of it shows over what is behind it; `nil`, all of it. A `var` with a value, so
    /// the memberwise initializer takes it or leaves it out.
    var opacity: Opacity? = nil
    /// How what is behind it is seen through it; `nil`, as it is.
    var backdrop: Backdrop? = nil
}

/// How what is behind a box is seen through it.
enum Backdrop: String {
    /// Blurred, as through frosted glass.
    case frosted
}

/// How a text, a day or a clock is drawn: its font, colour, overflow and frame, and the name UI
/// tests know it by (Ui.roc's `TextProps`, which all three carry).
struct TextFace: Equatable, Sendable {
    /// Its size: a text style, or fixed points.
    let font: FontSize
    /// How heavy its strokes are; `nil`, the text style's own.
    let weight: Weight?
    /// Which face it is drawn in.
    let design: Design
    /// Its colour.
    let color: RocColor
    /// What it does when it does not fit its width.
    let overflow: Overflow
    /// Its width and height.
    let frame: Frame
    /// The name UI tests know it by.
    let testID: TestID
}

/// A text's face, and how far apart its letters stand.
struct TextProps: Equatable, Sendable {
    /// How it is drawn.
    let face: TextFace
    /// How far apart its letters stand; `nil`, as the font sets them.
    let kerning: Kerning?
}

/// A pill's size: `large`, 56 points high (a screen's main button), its title after its icon if
/// it has one; or `regular`, 44 points high and only its title (a header's action).
enum PillSize: Equatable, Sendable {
    /// `large`, with what it shows before its title.
    case large(PillIcon)
    /// `regular`: its title alone.
    case regular
}

/// What a pill shows before its title: nothing, or an SF Symbol.
enum PillIcon: Equatable, Sendable {
    /// `none`: nothing.
    case none
    /// `symbol:` and an SF Symbol's name.
    case symbol(String)
}

/// Whether a button can be tapped.
enum Enabled: String, Sendable {
    /// `true` or `false`.
    case `true`, `false`

    /// Whether SwiftUI should refuse taps: only when it is not enabled.
    var disabled: Bool {
        switch self {
        case .true: false
        case .false: true
        }
    }
}

/// What a clock counts: the time since a second (Unix), or left until one, never below none.
enum Counting: Equatable, Sendable {
    /// Up from this second (Unix).
    case since(Int64)
    /// Down to this second (Unix).
    case until(Int64)
}

/// A decimal field's number as Roc holds it: none, or a number the field's range holds.
enum FieldNumber: Equatable, Sendable {
    /// No number.
    case empty
    /// A number the field's range holds.
    case number(Bounded)
}

/// A number exactly as Roc's `Dec` holds it: a whole number of 10^-18ths, in the same 128 bits,
/// so every number Roc writes, and every one typed to at most 18 places, is read without
/// rounding, and none is read that a `Dec` cannot hold.
struct DecNumber: Comparable, Sendable {
    /// The number times 10^18.
    fileprivate let attos: Int128

    /// 10^18: one, in attos.
    fileprivate static let one: Int128 = 1_000_000_000_000_000_000

    /// The number `negative` or not, its whole part `whole` and its fraction `fraction`, each
    /// only digits (either may be empty, as in `12,` or `,5`, but not both); nil for any other,
    /// for a fraction finer than 18 places, and for a number a `Dec` cannot hold.
    fileprivate init?(negative: Bool, whole wholeDigits: Substring, fraction fractionDigits: Substring) {
        guard !(wholeDigits.isEmpty && fractionDigits.isEmpty) else { return nil }
        var fraction = fractionDigits
        while fraction.last == "0" { fraction = fraction.dropLast() }
        let whole = wholeDigits.drop { $0 == "0" }
        guard whole.allSatisfy(\.isASCIIDigit), fraction.allSatisfy(\.isASCIIDigit),
            fraction.count <= 18, let wholePart = UInt128(whole.isEmpty ? "0" : whole),
            let fractionPart = UInt128(fraction.padding(toLength: 18, withPad: "0", startingAt: 0)),
            case (let scaled, false) = wholePart.multipliedReportingOverflow(by: UInt128(Self.one)),
            case (let magnitude, false) = scaled.addingReportingOverflow(fractionPart)
        else { return nil }
        // A `Dec` reaches one 10^-18th further below zero than above it.
        if negative, magnitude == UInt128(Int128.max) + 1 {
            attos = .min
            return
        }
        guard let attos = Int128(exactly: magnitude) else { return nil }
        self.attos = negative ? -attos : attos
    }

    /// The number in `text` exactly as Roc writes a `Dec`: a minus only below zero, digits
    /// with no leading zero (but `0` itself), then `.` and digits if it has a fraction. Nil for
    /// any other text (`+5`, `007.5`, `-0`).
    init?(posix text: Substring) {
        let negative = text.hasPrefix("-")
        guard let (whole, fraction) = posixDigits(negative ? text.dropFirst() : text),
            whole == "0" || !whole.hasPrefix("0")
        else { return nil }
        self.init(negative: negative, whole: whole, fraction: fraction)
        guard !negative || attos < 0 else { return nil }
    }

    /// The number written with `separator` before its fraction, if it has one, and a minus
    /// before it if it is below zero.
    fileprivate func written(_ separator: String) -> String {
        let (whole, fraction) = attos.magnitude.quotientAndRemainder(dividingBy: UInt128(Self.one))
        var digits = String(fraction)
        digits = String(repeating: "0", count: 18 - digits.count) + digits
        while digits.last == "0" { digits.removeLast() }
        let sign = attos < 0 ? "-" : ""
        return digits.isEmpty ? sign + String(whole) : sign + String(whole) + separator + digits
    }

    /// Whether `lhs` is below `rhs`.
    static func < (lhs: DecNumber, rhs: DecNumber) -> Bool { lhs.attos < rhs.attos }
}

/// The numbers a decimal field takes (Roc's `Ui.FieldRange`, sent with the field as its
/// `range`): from `min` to `max`, to `places` decimal places. Parsed once, so none has its min
/// above its max or more places than a `Dec` has.
struct FieldRange: Equatable, Sendable {
    private let min: DecNumber
    private let max: DecNumber
    /// 10^(18 - places): a number in the range is a whole number of these attos.
    private let step: Int128

    /// The range in `text` as Roc writes it: its min and max as Roc writes a `Dec`, then its
    /// places, from 0 to 18 with no leading zero, a colon between each (`0.01:99999.99:2`). Nil
    /// for any other.
    init?(posix text: Substring) {
        let parts = text.split(separator: ":", omittingEmptySubsequences: false)
        guard parts.count == 3, let min = DecNumber(posix: parts[0]), let max = DecNumber(posix: parts[1]), min <= max,
            !parts[2].isEmpty, parts[2].allSatisfy(\.isASCIIDigit), parts[2] == "0" || !parts[2].hasPrefix("0"),
            let places = Int(parts[2]), places <= 18
        else { return nil }
        self.min = min
        self.max = max
        step = (0..<(18 - places)).reduce(1) { soFar, _ in soFar * 10 }
    }

    /// Whether a number below zero may be in the range: its min is below zero, so a field of it
    /// needs a minus key.
    var reachesBelowZero: Bool { min.attos < 0 }

    /// `number`, if the range holds it: from its min to its max, to its places.
    func bounded(_ number: DecNumber) -> Bounded? {
        guard min <= number, number <= max, number.attos % step == 0 else { return nil }
        return Bounded(number: number)
    }
}

/// A number a decimal field's range holds. Only `FieldRange` makes one, from a number Roc sent
/// or one typed, so a field never shows or sends a number its range refuses.
struct Bounded: Equatable, Sendable {
    fileprivate let number: DecNumber

    fileprivate init(number: DecNumber) {
        self.number = number
    }

    /// The number as Roc writes a `Dec` (`1200.5`), for the field's `change`.
    var posix: String { number.written(".") }
}

extension FieldNumber {
    /// The number in `text` as the person typed it, in `locale`'s way of writing numbers: an
    /// optional minus, digits, and at most one decimal separator. Grouping separators are
    /// refused, as is anything else, and a number `range` does not hold; all of these, like no
    /// text, are none.
    init(parsing text: String, in range: FieldRange, locale: Locale = .current) {
        let trimmed = text.trimmingCharacters(in: .whitespaces)
        let negative = trimmed.hasPrefix("-")
        let parts = (negative ? String(trimmed.dropFirst()) : trimmed).components(separatedBy: Self.separator(locale))
        guard parts.count <= 2,
            let number = DecNumber(
                negative: negative, whole: parts[0][...], fraction: (parts.count == 2 ? parts[1] : "")[...]),
            let bounded = range.bounded(number)
        else {
            self = .empty
            return
        }
        self = .number(bounded)
    }

    /// `number` as the field shows it, in `locale`'s decimal separator and without grouping,
    /// so that `init(parsing:in:)` reads it back.
    static func text(_ number: Bounded, locale: Locale = .current) -> String {
        number.number.written(separator(locale))
    }

    /// What the field's `change` sends Roc: no text for none, or the number as Roc writes a `Dec`.
    var sent: String {
        switch self {
        case .empty: ""
        case .number(let number): number.posix
        }
    }

    /// `locale`'s decimal separator. Foundation gives every locale one; its type is optional
    /// only because `Locale` is a boundary type, so `.` stands in for a locale without one.
    private static func separator(_ locale: Locale) -> String { locale.decimalSeparator ?? "." }
}

/// `text` as digits, then `.` and digits if it has a fraction (`1200`, `1200.5`, `2.5`): Roc's
/// way of writing a `Dec`. Nil for any other text, so `+5`, ` 5`, `1e3` and `5.` are refused.
private func posixDigits(_ text: Substring) -> (whole: Substring, fraction: Substring)? {
    let parts = text.split(separator: ".", omittingEmptySubsequences: false)
    guard (1...2).contains(parts.count), parts.allSatisfy({ !$0.isEmpty && $0.allSatisfy(\.isASCIIDigit) })
    else { return nil }
    return (parts[0], parts.count == 2 ? parts[1] : "")
}

/// The number in `text` written as `posixDigits` reads it; nil for any other text.
private func posixDouble(_ text: Substring) -> Double? {
    posixDigits(text).flatMap { _ in Double(text) }
}

/// A `Dec` as Roc writes it: an optional minus, then `posixDigits`; nil for any other text.
private func signedPosixDouble(_ text: Substring) -> Double? {
    posixDouble(text.hasPrefix("-") ? text.dropFirst() : text).flatMap { _ in Double(text) }
}

extension Date {
    /// The second `unixSeconds` (Unix), as Roc writes a time.
    init(unixSeconds: Int64) {
        self.init(timeIntervalSince1970: TimeInterval(unixSeconds))
    }

    /// Whole Unix seconds, as Roc's times are.
    var unixSeconds: Int64 {
        Int64(timeIntervalSince1970.rounded(.down))
    }
}

extension Character {
    /// `0` to `9`, and no other digit.
    fileprivate var isASCIIDigit: Bool { ("0"..."9").contains(self) }
}

/// A decimal field's looks (`ui-decimal-field`).
struct DecimalFieldProps: Equatable, Sendable {
    /// What it shows while it is empty.
    let placeholder: Placeholder
    /// Its size: a text style, or fixed points.
    let font: FontSize
    /// How heavy its strokes are; `nil`, the text style's own.
    let weight: Weight?
    /// Which face it is drawn in.
    let design: Design
    /// The name UI tests find it by.
    let testID: TestID
    /// Its width and height.
    let frame: Frame
}

/// The line around a box: none; a line or dashes inside its edge; or a line centred on it.
enum Border: Equatable, Sendable {
    /// `none`: no line.
    case none
    /// `line:`: a line inside its edge.
    case line(RocColor, width: Double)
    /// `dashed:`: dashes inside its edge.
    case dashed(RocColor, width: Double)
    /// `outline:`: a line centred on its edge.
    case outline(RocColor, width: Double)
}

/// What VoiceOver reads for a row or a box: what is shown inside, or one sentence for all of it.
enum Spoken: Equatable, Sendable {
    /// What is shown inside, as it is.
    case asShown
    /// This one sentence for all of it.
    case spoken(String)
}

/// A row's looks (`ui-row`).
struct RowProps: Equatable, Sendable {
    /// The room between its children; `nil`, the phone's own.
    let spacing: Spacing?
    /// The room inside its edges.
    let padding: Insets
    /// How its children line up across.
    let alignment: VerticalAlign
    /// Its width and height.
    let frame: Frame
    /// What VoiceOver reads for it.
    let spoken: Spoken
    /// The name UI tests find it by.
    let testID: TestID
}

/// A sheet's looks (`ui-sheet`).
struct SheetProps: Equatable, Sendable {
    /// How tall it stands.
    let detent: Detent
    /// The colour behind what it holds.
    let fill: RocColor
    /// The room inside its edges.
    let padding: Insets
}

/// A question's words: its title, the message under it, the action (red) and cancel. Its test id
/// is known to the unit tests through Roc's view and never set on the alert's buttons (there it
/// made XCUITest see the action twice, a button inside a button); UI tests find them by words.
struct AlertProps: Equatable, Sendable {
    /// The question.
    let title: String
    /// The words under it.
    let message: String
    /// The action's title, drawn red.
    let action: String
    /// The cancel button's title.
    let cancel: String
    /// The name the unit tests know it by.
    let testID: TestID
}

/// A swiped card's sides, as VoiceOver names them (`ui-swipe`).
struct SwipeProps: Equatable, Sendable {
    /// What a swipe to the left does.
    let left: String
    /// What a swipe to the right does.
    let right: String
    /// The name UI tests find it by.
    let testID: TestID
}

/// What a drag down does to a swiped card (`ui-swipe`'s `down`).
enum SwipeDown: Equatable, Sendable {
    /// It is the scroll's around the card.
    case scrolls
    /// It takes the card off the bottom, which goes to the route; VoiceOver calls it `name`.
    case leaves(name: String, Route)
}

/// A segmented control's looks (`ui-segmented`).
struct SegmentedProps: Equatable, Sendable {
    /// Capsules (each choice with what VoiceOver says for it, in the colours Roc sent), or the
    /// system's segmented picker with its title.
    let style: ChoiceStyle
    /// Its width and height.
    let frame: Frame
    /// The name UI tests find it by.
    let testID: TestID
}

/// How a segmented control is drawn (Roc's `ChoiceStyle`): `colored`, capsules in the colours Roc
/// sent, each with what VoiceOver says for it; or `native`, the system's picker with its name.
enum ChoiceStyle: Equatable, Sendable {
    /// `colored`: capsules in these colours, each choice with what VoiceOver says for it.
    case colored(Chosen<SpokenChoice>, ChoiceColors)
    /// `native`: the system's picker, with its name if any.
    case native(name: ChoiceName, Chosen<String>)
}

/// A native picker's title (VoiceOver may read it; the phone does not show it), or none.
enum ChoiceName: Equatable, Sendable {
    /// No name.
    case unnamed
    /// This name.
    case named(String)
}

/// What a chart's days and values are called (VoiceOver reads both), how far its values reach,
/// its height in points, and the name UI tests know it by.
struct ChartProps: Equatable, Sendable {
    /// What the days along are called.
    let xLabel: String
    /// What the values up are called.
    let yLabel: String
    /// How far its values reach.
    let scale: ChartScale
    /// Its height in points.
    let height: Double
    /// The name UI tests know it by.
    let testID: TestID
}

/// A view of the app's own (`ui-native`).
struct NativeProps: Equatable, Sendable {
    /// Its name, as the app's Swift knows it.
    let name: String
    /// What Roc tells it.
    let words: String
    /// Its width and height.
    let frame: Frame
    /// The name UI tests know it by.
    let testID: TestID
}

/// A drawing's plan (`ui-drawing`): its size in units of the app's own, both above zero.
struct DrawingProps: Equatable, Sendable {
    /// How many units it is across.
    let across: Double
    /// How many units it is down.
    let down: Double
    /// What VoiceOver reads for it: each of its words, or one sentence for it all.
    let spoken: Spoken
    /// The name UI tests know it by.
    let testID: TestID
}

/// A place on a drawing's plan, in its units, from its top left corner.
struct Spot: Equatable, Sendable {
    /// How far right.
    let x: Int64
    /// How far down.
    let y: Int64
}

/// One of a drawing's shapes. Places and squares are in the plan's units, line widths and dots'
/// radii in points.
enum DrawnShape: Equatable, Sendable {
    /// The room inside its corners.
    case area([Spot], fill: RocColor)
    /// Lines from each place to the next.
    case path([Spot], ends: PathEnds, color: RocColor, width: Double, look: PathLook)
    /// A square about each centre.
    case squares([Spot], side: Double, fill: RocColor)
    /// A dot about each centre.
    case dots([Spot], radius: Double, fill: RocColor)
    /// Words centred on a place.
    case words(String, at: Spot, style: TextStyle, weight: Weight?, color: RocColor)
}

/// Whether a path's last place is joined to its first.
enum PathEnds: String, Sendable {
    /// `open` or `closed`.
    case open, closed
}

/// How a path is drawn.
enum PathLook: String, Sendable {
    /// `solid` or `dashed`.
    case solid, dashed
}

/// How far a chart's values reach: down to zero, or only across the values plotted.
enum ChartScale: String, Sendable {
    /// `from-zero`: down to zero.
    case fromZero = "from-zero"
    /// `fitted`: only across the values plotted.
    case fitted
}

/// One of a chart's layers: a line or dots through its points, oldest first.
enum ChartPlot: Equatable, Sendable {
    /// A line through its points.
    case line(ChartLineProps, [ChartPoint])
    /// A dot at each of its points.
    case dots(ChartDotsProps, [ChartPoint])
}

/// One point of a chart: a day and its value.
struct ChartPoint: Equatable, Sendable {
    /// The day.
    let at: Date
    /// Its value.
    let value: Double
}

/// A chart line's colour, how it runs from point to point, and its series.
struct ChartLineProps: Equatable, Sendable {
    /// Its colour.
    let color: RocColor
    /// How it runs from point to point.
    let shape: LineShape
    /// The series it belongs to.
    let series: ChartSeries
}

/// How a chart's line runs from point to point: straight, in steps, or a smooth curve.
enum LineShape: String, Sendable {
    /// `straight`, `steps` or `smooth`.
    case straight, steps, smooth
}

/// The series a line belongs to: none of its own, or one with a name VoiceOver reads.
enum ChartSeries: Equatable, Sendable {
    /// None of its own.
    case unnamed
    /// One with this name, which VoiceOver reads.
    case named(String)
}

/// Chart dots' colour and size.
struct ChartDotsProps: Equatable, Sendable {
    /// Their colour.
    let color: RocColor
    /// How big they are.
    let size: DotSize
}

/// How big a chart's dots are: Swift Charts' own size, or an area in square points, above zero
/// (Ui.roc's `DotSize`).
enum DotSize: Equatable, Sendable, RawRepresentable {
    /// `standard`: Swift Charts' own size.
    case standard
    /// A whole number: an area of that many square points.
    case area(UInt32)

    /// `standard`, or a whole number of square points above zero; nil for any other.
    init?(rawValue: String) {
        if rawValue == "standard" {
            self = .standard
            return
        }
        guard !rawValue.isEmpty, rawValue.allSatisfy(\.isASCIIDigit), let points = UInt32(rawValue), points >= 1
        else { return nil }
        self = .area(points)
    }

    /// The word Ui.roc sends: `standard`, or the area in square points.
    var rawValue: String {
        switch self {
        case .standard: "standard"
        case .area(let points): String(points)
        }
    }
}

// MARK: Parsing

extension RocViews {
    /// What Roc's view shows: the view at the top. Each element is parsed only if it or
    /// something in it changed since it was last parsed.
    mutating func root() -> RocChild {
        guard let top = viewRoots[AppSlot.top] else {
            Self.fatal("the view at the top, in \(AppSlot.top), is not drawn")
        }
        return RocChild(id: top, element: element(of: top))
    }

    /// The elements in `element`. A `ui-view-slot` (where a screen is drawn as plain data, its
    /// only attribute the slot's name) stands for the elements in it, in its place.
    private func elements(in element: Element) -> [Key] {
        element.children.flatMap { child -> [Key] in
            switch nodes[child] {
            case .element(let inner) where inner.name == Self.slotName:
                guard Array(inner.attributes.keys) == [Self.slotAttribute], inner.events.isEmpty else {
                    Self.fatal("ui-view-slot with attributes other than its name, or events")
                }
                return elements(in: inner)
            case .element: return [child]
            case .text(let text): Self.fatal("text \"\(text)\" directly in \(element.name)")
            case .none: Self.fatal("\(child) is not there")
            }
        }
    }

    private mutating func children(in element: Element) -> [RocChild] {
        elements(in: element).map { RocChild(id: $0, element: self.element(of: $0)) }
    }

    /// The only element in `element`.
    private mutating func child(in element: Element) -> RocChild {
        let kids = children(in: element)
        guard kids.count == 1, let only = kids.first else { Self.fatal("\(element.name) holds \(kids.count) elements") }
        return only
    }

    /// The text in `element`: its text nodes, joined.
    private func text(in element: Element) -> String {
        element.children.map { child in
            switch nodes[child] {
            case .text(let text): text
            case .element(let inner): Self.fatal("\(inner.name) inside \(element.name), which holds text")
            case .none: Self.fatal("\(child) is not there")
            }
        }.joined()
    }

    /// A chart's plots, in Roc's order: each a line or dots. A plot is read with its chart (it
    /// is never a view of its own), so a change to a plot reads its chart again.
    private func plots(in element: Element) -> [ChartPlot] {
        elements(in: element).map { key in
            guard case .element(let child) = nodes[key], child.children.isEmpty else {
                Self.fatal("\(key) in ui-chart is not a plot")
            }
            var read = Attributes(child)
            defer { read.done() }
            switch child.name {
            case "ui-chart-line":
                return .line(
                    ChartLineProps(color: read.color("color"), shape: read.word("shape"), series: read.series()),
                    read.points())
            case "ui-chart-dots":
                return .dots(ChartDotsProps(color: read.color("color"), size: read.word("size")), read.points())
            default:
                Self.fatal("\(child.name), which is not a chart's plot")
            }
        }
    }

    /// A drawing's shapes, in Roc's order, read with it as a chart's plots are.
    private func shapes(in element: Element) -> [DrawnShape] {
        elements(in: element).map { key in
            guard case .element(let child) = nodes[key] else { Self.fatal("\(key) in ui-drawing is not a shape") }
            var read = Attributes(child)
            defer { read.done() }
            if child.name == "ui-shape-words" {
                return .words(
                    text(in: child), at: read.spot(), style: read.word("text-style"),
                    weight: read.optionalWord("weight"),
                    color: read.color("color"))
            }
            guard child.children.isEmpty else { Self.fatal("\(child.name) holds \(child.children)") }
            switch child.name {
            case "ui-shape-area": return .area(read.spots(), fill: read.color("fill"))
            case "ui-shape-path":
                return .path(
                    read.spots(), ends: read.word("shape"), color: read.color("color"), width: read.halves("size"),
                    look: read.word("border"))
            case "ui-shape-squares":
                return .squares(read.spots(), side: read.length("size"), fill: read.color("fill"))
            case "ui-shape-dots": return .dots(read.spots(), radius: read.halves("radius"), fill: read.color("fill"))
            default: Self.fatal("\(child.name), which is not a drawing's shape")
            }
        }
    }

    /// A tab bar's parts: what stands above every tab (its first element), then its tabs, the
    /// one titled `chosen` chosen. A tab is read with its tab bar (it is never a view of its
    /// own); a change at any depth inside a tab reads its tab bar again, since `changed` forgets
    /// up to the root, and the pages' unchanged views are kept.
    private mutating func tabBar(in element: Element, chosen: String) -> (above: RocChild, tabs: Chosen<TabPage>) {
        let keys = elements(in: element)
        guard let first = keys.first else { Self.fatal("ui-tab-bar without what stands above its tabs") }
        var pages: [TabPage] = []
        for key in keys.dropFirst() {
            guard case .element(let tab) = nodes[key], tab.name == "ui-tab" else {
                Self.fatal("\(key) in ui-tab-bar is not a ui-tab")
            }
            var read = Attributes(tab)
            let title = read.string("title")
            let symbol = read.string("symbol")
            let select = read.event("select")
            read.done()
            pages.append(TabPage(title: title, symbol: symbol, select: select, content: children(in: tab)))
        }
        guard Set(pages.map(\.title)).count == pages.count, let at = pages.firstIndex(where: { $0.title == chosen })
        else { Self.fatal("ui-tab-bar chose \(chosen) among \(pages.map(\.title))") }
        return (
            RocChild(id: first, element: self.element(of: first)),
            Chosen(before: Array(pages[..<at]), chosen: pages[at], after: Array(pages[(at + 1)...]))
        )
    }

    /// What `element` shows. Only `element(of:)` calls this, keeping what it returns.
    mutating func parse(_ element: Element) -> RocElement {
        var read = Attributes(element)
        let shown: RocElement
        switch element.name {
        case "ui-vstack":
            shown = .vstack(VStackProps(reading: &read), children(in: element))
        case "ui-hstack":
            shown = .hstack(HStackProps(reading: &read), children(in: element))
        case "ui-box":
            shown = .box(
                BoxProps(
                    fill: read.color("fill"), border: read.border(), radius: read.radius(),
                    padding: read.insets("padding"), alignment: read.word("alignment"),
                    frame: read.frame(), spoken: read.spoken(), testID: read.testID(), opacity: read.opacity(),
                    backdrop: read.optionalWord("backdrop")),
                children(in: element))
        case "ui-layered":
            let layers = children(in: element)
            guard layers.count == 2 else { Self.fatal("ui-layered holds \(layers.count) views, not two") }
            shown = .layered(behind: layers[0], front: layers[1])
        case "ui-scroll":
            // The height a macOS window opens at; a phone's screen has none.
            _ = read.number("opening-height")
            shown = .scroll(ScrollProps(reading: &read), children(in: element))
        case "ui-text":
            shown = .text(read.textProps(), text(in: element))
        case "ui-day":
            guard element.children.isEmpty else { Self.fatal("ui-day holds \(element.children)") }
            shown = .day(read.textFace(), seconds: read.seconds("seconds"), lead: read.dayLead())
        case "ui-symbol":
            guard element.children.isEmpty else { Self.fatal("ui-symbol holds \(element.children)") }
            shown = .symbol(SymbolProps(reading: &read))
        case "ui-button":
            shown = .button(&read, title: text(in: element))
        case "ui-text-area":
            shown = .textArea(&read)
        case "ui-toggle":
            shown = .toggle(&read, title: text(in: element))
        case "ui-segmented":
            read.exactly("enabled", "true")
            read.exactly("size", "regular")
            shown = .segmented(
                SegmentedProps(style: read.choiceStyle(), frame: read.frame(), testID: read.testID()),
                change: read.event("change"))
        case "ui-chart":
            shown = .chart(
                ChartProps(
                    xLabel: read.string("x-label"), yLabel: read.string("y-label"), scale: read.word("scale"),
                    height: read.number("height"), testID: read.testID()),
                plots: plots(in: element))
        case "ui-tab-bar":
            read.exactly("design", "rounded")
            let (above, tabs) = tabBar(in: element, chosen: read.string("value"))
            shown = .tabBar(
                TabBarProps(tint: read.color("tint"), background: read.color("background")), above: above, tabs: tabs)
        case "ui-native":
            guard element.children.isEmpty else { Self.fatal("ui-native holds \(element.children)") }
            shown = .native(
                NativeProps(
                    name: read.string("name"), words: read.string("words"), frame: read.frame(), testID: read.testID()),
                said: read.optionalEvent("said"))
        case "ui-drawing":
            shown = .drawing(
                DrawingProps(
                    across: read.length("across"), down: read.length("down"), spoken: read.spoken(),
                    testID: read.testID()),
                shapes(in: element), DrawingHears(tap: read.optionalEvent("spot"), hold: read.optionalEvent("held")))
        case "ui-spacer":
            shown = .spacer(SpacerProps(reading: &read))
        case "ui-row":
            read.exactly("distribution", "gravity")
            shown = .row(
                RowProps(
                    spacing: read.spacing(), padding: read.insets("padding"), alignment: read.word("alignment"),
                    frame: read.frame(), spoken: read.spoken(), testID: read.testID()),
                children(in: element), select: read.event("select"))
        case "ui-navigation":
            // The root page, then the pages pushed over it, in order.
            let pages = children(in: element)
            guard let root = pages.first else { Self.fatal("ui-navigation without its root page") }
            shown = .navigation(root: root, pushed: Array(pages.dropFirst()), back: read.event("back"))
        case "ui-more":
            guard element.children.isEmpty else { Self.fatal("ui-more holds \(element.children)") }
            shown = .more(shown: read.event("shown"))
        case "ui-clock":
            guard element.children.isEmpty else { Self.fatal("ui-clock holds \(element.children)") }
            shown = .clock(read.textFace(), read.clock())
        case "ui-named":
            shown = .named(read.string("name"), child(in: element))
        case "ui-long-list":
            shown = .longList(
                count: read.count("count"), from: read.count("from"), children(in: element), rows: read.event("rows"))
        case "ui-until":
            shown = .until(seconds: read.seconds("seconds"), child(in: element))
        case "ui-decimal-field":
            guard element.children.isEmpty else { Self.fatal("ui-decimal-field holds \(element.children)") }
            let range = read.fieldRange()
            shown = .decimalField(
                DecimalFieldProps(
                    placeholder: read.placeholder(), font: read.font(), weight: read.optionalWord("weight"),
                    design: read.word("design"), testID: read.testID(), frame: read.frame()),
                range: range, number: read.fieldNumber(in: range), change: read.event("change"))
        case "ui-swipe":
            shown = .swipe(
                SwipeProps(left: read.string("left"), right: read.string("right"), testID: read.testID()),
                child(in: element), left: read.event("left"), right: read.event("right"),
                down: read.optional("down").map { .leaves(name: $0, read.event("down")) } ?? .scrolls)
        case "ui-sheet":
            shown = .sheet(
                SheetProps(detent: read.word("detent"), fill: read.color("fill"), padding: read.insets("padding")),
                child(in: element), dismiss: read.event("dismiss"))
        case "ui-alert":
            guard element.children.isEmpty else { Self.fatal("ui-alert holds \(element.children)") }
            shown = .alert(
                AlertProps(
                    title: read.string("title"), message: read.string("message"), action: read.string("action"),
                    cancel: read.string("cancel"), testID: read.testID()),
                confirm: read.event("confirm"), cancel: read.event("cancel"))
        default:
            guard let control = UsedControls.all.first(where: { $0.tag == element.name }) else {
                Self.fatal("element \(element.name), which the renderer does not draw")
            }
            let isClosed = element.attributes["is-expanded"] == "false"
            shown = .control(
                AnyRocControl(control: control.init(reading: &read), isClosed: isClosed), children(in: element))
        }
        read.done()
        return shown
    }
}

/// An element's attributes and events, each read once; what is left unread at the end is a
/// fatal error. Internal, not private, for RocGenerated.swift's parsing.
struct Attributes {
    private let element: String
    private var attributes: [String: String]
    private var events: [String: Route]

    /// The attributes and events of `element`, none read yet.
    init(_ element: RocViews.Element) {
        self.element = element.name
        self.attributes = element.attributes
        self.events = element.events
    }

    /// The end of reading: a fatal error if an attribute or event is left unread.
    func done() {
        guard attributes.isEmpty, events.isEmpty else {
            RocViews.fatal(
                "\(element) has \(attributes.keys.sorted()) and events \(events.keys.sorted()) the renderer does not read"
            )
        }
    }

    /// An attribute Ui.roc sends only when it applies. Internal for RocGenerated.swift's
    /// parsing.
    mutating func optional(_ name: String) -> String? {
        attributes.removeValue(forKey: name)
    }

    /// Whether the attribute `name` was sent and is not read yet.
    func has(_ name: String) -> Bool { attributes[name] != nil }

    /// The attribute `name`, which Ui.roc always sends; a fatal error without it. Internal for
    /// RocGenerated.swift's parsing.
    mutating func string(_ name: String) -> String {
        guard let value = optional(name) else { RocViews.fatal("\(element) without \(name)") }
        return value
    }

    /// Where the event `type` goes; a fatal error without a listener for it.
    mutating func event(_ type: String) -> Route {
        guard let route = optionalEvent(type) else {
            RocViews.fatal("\(element) without a \(type) listener")
        }
        return route
    }

    /// Where the event `type` goes, if the element listens for it.
    mutating func optionalEvent(_ type: String) -> Route? {
        events.removeValue(forKey: type)
    }

    /// A fatal error for `value`, the attribute `name`, which the renderer does not draw.
    /// Internal for RocGenerated.swift's parsing.
    func wrong(_ name: String, _ value: String) -> Never {
        RocViews.fatal("\(name)=\"\(value)\" on \(element), which the renderer does not draw")
    }

    /// An attribute whose only word `Ui.roc` sends is `only`.
    mutating func exactly(_ name: String, _ only: String) {
        let value = string(name)
        guard value == only else { wrong(name, value) }
    }

    /// The attribute `name` as one of `Word`'s words; a fatal error for any other.
    mutating func word<Word: RawRepresentable<String>>(_ name: String) -> Word {
        word(name, string(name))
    }

    /// The attribute `name` as one of `Word`'s words, which Ui.roc sends only when it is set;
    /// `nil` without it, and a fatal error for any other word.
    mutating func optionalWord<Word: RawRepresentable<String>>(_ name: String) -> Word? {
        optional(name).map { value in word(name, value) }
    }

    /// `value`, the attribute `name`, as one of `Word`'s words; a fatal error for any other.
    private func word<Word: RawRepresentable<String>>(_ name: String, _ value: String) -> Word {
        guard let word = Word(rawValue: value) else { wrong(name, value) }
        return word
    }

    /// A whole number as Ui.roc writes a `U32`: decimal digits only. Internal for
    /// RocGenerated.swift's parsing.
    static func whole(_ text: Substring) -> UInt32? {
        guard !text.isEmpty, text.allSatisfy(\.isASCIIDigit) else { return nil }
        return UInt32(text)
    }

    /// The attribute `name`: a whole number, as a `Double`.
    mutating func number(_ name: String) -> Double {
        let value = string(name)
        guard let number = Self.whole(value[...]) else { wrong(name, value) }
        return Double(number)
    }

    /// The attribute `name`: a length on a drawing's plan, a whole number of units above none.
    mutating func length(_ name: String) -> Double {
        let length = number(name)
        guard length > 0 else { wrong(name, "0") }
        return length
    }

    /// A box's `radius`: `square`, a whole number of points, or `capsule`.
    mutating func radius() -> Radius {
        let value = string("radius")
        if value == "square" { return .square }
        if value == "capsule" { return .capsule }
        guard let points = Self.whole(value[...]) else { wrong("radius", value) }
        return .points(Double(points))
    }

    /// The attribute `name`: a colour as Ui.roc writes it.
    mutating func color(_ name: String) -> RocColor {
        let value = string(name)
        guard let color = Self.color(value) else { wrong(name, value) }
        return color
    }

    /// A colour as Ui.roc writes it: `label`, `clear`, `adaptive:RRGGBB:RRGGBB`, or
    /// `translucent:RRGGBB:RRGGBB:` and a whole percentage from 1 to 99.
    static func color(_ value: String) -> RocColor? {
        switch value {
        case "label": return .label
        case "clear": return .clear
        default:
            let parts = value.split(separator: ":", omittingEmptySubsequences: false)
            if parts.count == 4, parts[0] == "translucent", let light = hex6(parts[1]), let dark = hex6(parts[2]),
                let percent = whole(parts[3]), let opacity = Percent(percent: percent)
            {
                return .translucent(light: light, dark: dark, opacity: opacity)
            }
            guard parts.count == 3, parts[0] == "adaptive", let light = hex6(parts[1]), let dark = hex6(parts[2])
            else { return nil }
            return .adaptive(light: light, dark: dark)
        }
    }

    /// `0xRRGGBB` as Ui.roc writes it: six lowercase hexadecimal digits.
    private static func hex6(_ text: Substring) -> UInt32? {
        guard text.count == 6, text.allSatisfy({ "0123456789abcdef".contains($0) }) else { return nil }
        return UInt32(text, radix: 16)
    }

    /// The font: the text style at its own size, or a fixed point size. Ui.roc sends a text style
    /// either way; with a fixed size it is the default, `body`, and means nothing.
    mutating func font() -> FontSize {
        let size = string("font-size")
        if size == "standard" { return .style(word("text-style")) }
        guard let points = Self.whole(size[...]) else { wrong("font-size", size) }
        exactly("text-style", "body")
        return .fixed(points: Double(points))
    }

    /// The attribute `name`: a frame's side, `auto`, `fill`, or `fixed:` or `at-least:` and a whole
    /// number of points.
    mutating func length(_ name: String) -> Length {
        let value = string(name)
        switch value {
        case "auto": return .auto
        case "fill": return .fill
        default:
            if value.hasPrefix("fixed:"), let points = Self.whole(value.dropFirst("fixed:".count)) {
                return .fixed(Double(points))
            }
            guard value.hasPrefix("at-least:"), let points = Self.whole(value.dropFirst("at-least:".count)) else {
                wrong(name, value)
            }
            return .atLeast(Double(points))
        }
    }

    /// An element's `width` and `height` (its `squeeze` is always `standard`).
    mutating func frame() -> Frame {
        exactly("squeeze", "standard")
        return Frame(width: length("width"), height: length("height"))
    }

    /// A text's face, its frame and its test id, what a text, a day and a clock all carry.
    mutating func textFace() -> TextFace {
        exactly("text-align", "natural")
        return TextFace(
            font: font(), weight: optionalWord("weight"), design: word("design"), color: color("color"),
            overflow: overflow(), frame: frame(), testID: testID())
    }

    /// A text's face and its kerning, which only a text carries.
    mutating func textProps() -> TextProps {
        TextProps(face: textFace(), kerning: kerning())
    }

    /// `truncate-tail`, `wrap`, `whole`, or `shrink:` and the smallest scale as a whole percentage.
    mutating func overflow() -> Overflow {
        let value = string("overflow")
        switch value {
        case "truncate-tail": return .truncateTail
        case "wrap": return .wrap
        case "whole": return .whole
        default:
            guard value.hasPrefix("shrink:"), let percent = Self.whole(value.dropFirst("shrink:".count)),
                let scale = Percent(percent: percent)
            else { wrong("overflow", value) }
            return .shrink(scale)
        }
    }

    /// `lead`, sent only for a day after words.
    mutating func dayLead() -> DayLead {
        optional("lead").map(DayLead.after) ?? .alone
    }

    /// A `U64` that counts rows, as Roc writes it: decimal digits.
    mutating func count(_ name: String) -> Int {
        let value = string(name)
        guard let count = Int(value), count >= 0 else { wrong(name, value) }
        return count
    }

    /// Unix seconds, as Roc writes an `I64`: an optional minus, then decimal digits.
    mutating func seconds(_ name: String) -> Int64 {
        let value = string(name)
        guard let seconds = Self.signedWhole(value[...].utf8) else { wrong(name, value) }
        return seconds
    }

    /// An `I64` as Roc writes it: an optional minus, then decimal digits. Read by its bytes: a drawing's
    /// places are thousands of these.
    private static func signedWhole(_ text: Substring.UTF8View) -> Int64? {
        let isNegative = text.first == UInt8(ascii: "-")
        let digits = isNegative ? text.dropFirst() : text
        guard !digits.isEmpty else { return nil }
        var number: Int64 = 0
        for byte in digits {
            guard (UInt8(ascii: "0")...UInt8(ascii: "9")).contains(byte) else { return nil }
            let digit = Int64(byte - UInt8(ascii: "0"))
            let (tens, tooLong) = number.multipliedReportingOverflow(by: 10)
            // Taken away for a number below zero, whose lowest has no opposite.
            let (next, tooFar) =
                isNegative ? tens.subtractingReportingOverflow(digit) : tens.addingReportingOverflow(digit)
            guard !tooLong, !tooFar else { return nil }
            number = next
        }
        return number
    }

    /// The bezel, the colours it carries, and its icon and title: a large pill may show an icon
    /// before its title, and a capsule-icon or borderless-icon button shows one, its title
    /// hidden. Every other button is regular, so `size` says nothing more.
    mutating func bezel() -> Bezel {
        switch string("bezel") {
        case "pill":
            exactly("title-display", "visible")
            let size: PillSize
            switch string("size") {
            case "large": size = .large(icon())
            case "regular":
                exactly("icon", "none")
                size = .regular
            case let value: wrong("size", value)
            }
            return .pill(fill: color("fill"), ink: color("ink"), size: size)
        case "borderless":
            exactly("size", "regular")
            switch (string("title-display"), icon()) {
            case ("visible", .none):
                guard let ink = optional("ink") else { return .borderless(ink: .tint) }
                guard let color = Self.color(ink) else { wrong("ink", ink) }
                return .borderless(ink: .color(color))
            case ("hidden", .symbol(let symbol)):
                return .borderlessIcon(ink: color("ink"), symbol: symbol)
            case ("visible", .symbol(let symbol)):
                wrong("icon", "symbol:\(symbol)")
            case ("hidden", .none):
                wrong("icon", "none")
            case (let display, _):
                // Words from the wire (the boundary), not an owned union: here the display
                // itself is neither visible nor hidden.
                wrong("title-display", display)
            }
        case "borderless-headline":
            exactly("size", "regular")
            titled()
            return .borderlessHeadline
        case "capsule-icon":
            exactly("size", "regular")
            exactly("title-display", "hidden")
            guard case .symbol(let symbol) = icon() else { wrong("icon", "none") }
            return .capsuleIcon(fill: color("fill"), ink: color("ink"), symbol: symbol)
        case let value: wrong("bezel", value)
        }
    }

    /// A button's `icon`: `none`, or `symbol:` and an SF Symbol's name.
    private mutating func icon() -> PillIcon {
        let value = string("icon")
        if value == "none" { return .none }
        guard value.hasPrefix("symbol:"), case let symbol = String(value.dropFirst("symbol:".count)), !symbol.isEmpty
        else { wrong("icon", value) }
        return .symbol(symbol)
    }

    /// A button that shows its title and no icon.
    private mutating func titled() {
        exactly("icon", "none")
        exactly("title-display", "visible")
    }

    /// A box's `border`: `none`, or `line:`, `dashed:` or `outline:`, its width in points, `:`,
    /// and its colour.
    mutating func border() -> Border {
        let value = string("border")
        if value == "none" { return .none }
        let parts = value.split(separator: ":", maxSplits: 2, omittingEmptySubsequences: false)
        guard parts.count == 3, let width = posixDouble(parts[1]), width > 0, let color = Self.color(String(parts[2]))
        else {
            wrong("border", value)
        }
        switch parts[0] {
        case "line": return .line(color, width: width)
        case "dashed": return .dashed(color, width: width)
        case "outline": return .outline(color, width: width)
        default: wrong("border", value)
        }
    }

    /// A clock's `counts`: `since:` or `until:`, then Unix seconds.
    mutating func clock() -> Counting {
        let value = string("counts")
        let parts = value.split(separator: ":", maxSplits: 1, omittingEmptySubsequences: false)
        guard parts.count == 2, let seconds = Self.signedWhole(parts[1].utf8) else { wrong("counts", value) }
        switch parts[0] {
        case "since": return .since(seconds)
        case "until": return .until(seconds)
        default: wrong("counts", value)
        }
    }

    /// A decimal field's `range`: the numbers it takes, as Roc's `Ui.FieldRange` writes them.
    mutating func fieldRange() -> FieldRange {
        let value = string("range")
        guard let range = FieldRange(posix: value[...]) else { wrong("range", value) }
        return range
    }

    /// A decimal field's `number`, sent only when it holds one: a number `range` holds, as Roc
    /// writes a `Dec`.
    mutating func fieldNumber(in range: FieldRange) -> FieldNumber {
        guard let value = optional("number") else { return .empty }
        guard let number = DecNumber(posix: value[...]).flatMap(range.bounded) else { wrong("number", value) }
        return .number(number)
    }

    /// A row's or a box's own VoiceOver words (`label`), sent only when it has them.
    mutating func spoken() -> Spoken {
        optional("label").map(Spoken.spoken) ?? .asShown
    }

    /// `data-testid`, sent only for a control UI tests find.
    mutating func testID() -> TestID {
        optional("data-testid").map(TestID.tested) ?? .untested
    }

    /// `placeholder`, sent only for a field or text area that shows one.
    mutating func placeholder() -> Placeholder {
        optional("placeholder").map(Placeholder.shown) ?? .noPlaceholder
    }

    /// A text area's placeholder, after its one face (`design "proportional"`), which it checks.
    mutating func placeholderInProportional() -> Placeholder {
        exactly("design", "proportional")
        return placeholder()
    }

    /// Lines, none when empty.
    private func lines(_ value: String) -> [String] {
        value.isEmpty ? [] : value.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
    }

    /// A segmented control's style: capsules when Roc sends their colours (Ui.roc's `Colored`
    /// look), with each title's VoiceOver name; otherwise Luke's `Native` look, which comes with
    /// `AsTitled` (no `labels`), as the system's picker with its `name` if any.
    mutating func choiceStyle() -> ChoiceStyle {
        guard let chosenFill = optional("chosen-fill") else {
            return .native(name: optional("name").map(ChoiceName.named) ?? .unnamed, titles())
        }
        guard let fill = Self.color(chosenFill) else { wrong("chosen-fill", chosenFill) }
        let choices = choices()
        return .colored(
            choices,
            ChoiceColors(chosenFill: fill, chosenInk: color("chosen-ink"), fill: color("fill"), ink: color("ink")))
    }

    /// The titles (`choices`) with the one named by `value` chosen, and its index.
    private mutating func chosenIndex() -> (titles: [String], index: Int) {
        let titles = lines(string("choices"))
        let value = string("value")
        guard let index = titles.firstIndex(of: value) else { wrong("value", value) }
        return (titles, index)
    }

    /// The titles, the one named by `value` chosen.
    private mutating func titles() -> Chosen<String> {
        let (titles, index) = chosenIndex()
        return Self.chosen(titles, at: index)
    }

    /// The titles, each with its VoiceOver name (`labels`), the one named by `value` chosen.
    private mutating func choices() -> Chosen<SpokenChoice> {
        let (titles, index) = chosenIndex()
        let spoken = string("labels")
        guard let labels = Self.counted(spoken[...].utf8), labels.count == titles.count else { wrong("labels", spoken) }
        return Self.chosen(zip(titles, labels).map(SpokenChoice.init), at: index)
    }

    /// `labels` as Ui.roc writes them: each one its length in UTF-8 bytes, a colon, then that
    /// many bytes, which may hold any text (a name is data). Nil unless the whole value
    /// is such names, end to end.
    private static func counted(_ bytes: Substring.UTF8View) -> [String]? {
        guard let colon = bytes.firstIndex(of: UInt8(ascii: ":")), let count = whole(Substring(bytes[..<colon])),
            let end = bytes.index(bytes.index(after: colon), offsetBy: Int(count), limitedBy: bytes.endIndex),
            let label = String(bytes[bytes.index(after: colon)..<end])
        else { return nil }
        if end == bytes.endIndex { return [label] }
        return counted(bytes[end...]).map { [label] + $0 }
    }

    /// `choices` with the one at `index` (one of its indices) chosen.
    private static func chosen<Choice>(_ choices: [Choice], at index: Int) -> Chosen<Choice> {
        Chosen(before: Array(choices[..<index]), chosen: choices[index], after: Array(choices[(index + 1)...]))
    }

    /// A chart line's `series`, sent only when it has one.
    mutating func series() -> ChartSeries {
        optional("series").map(ChartSeries.named) ?? .unnamed
    }

    /// The attribute `name`: points on the screen, above zero, whole or and a half.
    mutating func halves(_ name: String) -> Double {
        let value = string(name)
        guard let points = posixDouble(value[...]), points > 0 else { wrong(name, value) }
        return points
    }

    /// A shape's `points`: places on its plan, each `x,y` in whole units, one space apart; none when
    /// empty.
    mutating func spots() -> [Spot] {
        let value = string("points")
        if value.isEmpty { return [] }
        return value[...].utf8.split(separator: UInt8(ascii: " "), omittingEmptySubsequences: false).map { piece in
            guard let spot = Self.spot(piece) else { wrong("points", value) }
            return spot
        }
    }

    /// The one place words are centred on, as `points`.
    mutating func spot() -> Spot {
        let value = string("points")
        guard let spot = Self.spot(value[...].utf8) else { wrong("points", value) }
        return spot
    }

    /// A place as Roc writes it: `x,y`.
    private static func spot(_ text: Substring.UTF8View) -> Spot? {
        let parts = text.split(separator: UInt8(ascii: ","), omittingEmptySubsequences: false)
        guard parts.count == 2, let x = signedWhole(parts[0]), let y = signedWhole(parts[1]) else { return nil }
        return Spot(x: x, y: y)
    }

    /// A plot's `points`: each `at:value` (Unix seconds, then the value as Roc writes a `Dec`,
    /// which may be below zero), one space apart, oldest first; none when empty.
    mutating func points() -> [ChartPoint] {
        let value = string("points")
        if value.isEmpty { return [] }
        return value.split(separator: " ", omittingEmptySubsequences: false).map { piece in
            let parts = piece.split(separator: ":", omittingEmptySubsequences: false)
            guard parts.count == 2, let at = Self.signedWhole(parts[0].utf8), let number = signedPosixDouble(parts[1])
            else {
                wrong("points", value)
            }
            return ChartPoint(at: Date(unixSeconds: at), value: number)
        }
    }
}
