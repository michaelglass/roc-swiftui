import Charts
import SwiftUI

/// A screen Roc draws (`RocViews.root`, parsed into `RocElement`s), shown with SwiftUI. Each tap
/// or keystroke goes to `event` with its route and payload; the app sends it to Roc, which drops
/// it if its view has gone.
///
/// How Roc's looks are drawn, so a Roc screen looks as a SwiftUI screen would:
/// - A box lines its content up leading, with its padding, then its frame, then its fill behind
///   a rectangle, a continuous rounded rectangle of its radius, or a capsule. A square box's
///   fill (a screen's own background) reaches under the safe areas where it meets them, as
///   SwiftUI's `background` does; a rounded box's or a capsule's stays within them, as
///   `background(_:in:)` does, so a rounded box's never reaches under the status bar. Its border
///   sits on that shape: an `outline` is a line centred on the edge; a `line` or `dashed` border
///   (5-point dashes) lies inside it.
/// - A frame: `fill` takes all the room offered, `atLeast` at least its points, `auto` the
///   view's own size. A stack whose children line up `fill` gives each the stack's width; one
///   that shares its length `fillEqually` gives each an equal part.
/// - A stack's spacing not set is SwiftUI's own, which depends on what stands next to what
///   (none beside a spacer), so a line leaves its words the room SwiftUI's own would.
/// - A horizontal stack is as tall as its children need: offered less (a stack of stacks at
///   large type sizes), SwiftUI would trim a wrapping text in it to one line. It is the stack,
///   not the text, that takes its height, so its texts share its width as SwiftUI's own do.
///   Above the tabs it is cut to the room it has instead: what stands above them, too long for
///   the screen, trims its words and leaves the tab bar on the screen.
/// - A text keeps to one line, truncating its tail, unless it wraps or shrinks (one line, scaled
///   down to fit as far as its smallest scale); its letters stand as far apart as it says;
///   `.label` is the primary colour, an adaptive colour its light or dark value. A day is such a
///   text, after its lead if it has one. A translucent colour is its adaptive colour at its
///   percentage of opacity.
/// - A clock is such a text in a `TimelineView` redrawn each second, so it ticks with no turn of
///   Roc's: the time since its start, or left until its end (rounded up, never below none).
/// - `until` shows its child until its second (Unix), then nothing, with no turn of Roc's: a
///   `TimelineView` checks the time each second from when it is drawn.
/// - A named part (`Draw.named`) looks as what it holds; Roc's effects find it by its name.
/// - A long list is a scroll of rows of one height, the built ones among empty room (`RocLongList`).
/// - A box VoiceOver reads as one sentence ignores what is inside it and says that sentence. A
///   symbol is hidden from VoiceOver: Roc sends it nothing to say.
/// - A large pill button is `PillButtonStyle` in its fill and ink (56 pt, headline), after its
///   symbol if it has one; a regular pill is a header's action (a bold rounded
///   subheadline on a capsule as wide as its title, 44 pt); a borderless button is its title in
///   its ink, or a bold rounded headline in its role's tint. A button not enabled is disabled (a
///   large pill dimmed).
/// - A decimal field is a one-line `TextField` with the decimal keypad (or, for a range below
///   zero, a keyboard with a minus), its digits trailing. It keeps what was typed while Roc's
///   number reads the same (so `12,` stays), and shows Roc's
///   number otherwise; it sends Roc the number typed as Roc writes a `Dec` if the range Roc sent
///   with the field holds it, or nothing.
/// - Choices are `CapsuleChoices` in their colours; VoiceOver
///   reads each choice's spoken label. A native choice is the system's segmented `Picker`, titled
///   by its name.
/// - A chart is Swift Charts' `Chart`, each plot drawn over the ones before: a line, straight,
///   in steps or smooth, in its series if it has one; or dots, Swift Charts' size or an area in
///   square points. Its values reach down to zero or only across the values.
/// - A text area is a vertical text field growing within its line range. Focused, the scroll it
///   is in brings it into view (centred above the keyboard, as far as the content allows).
/// - A borderless icon button is only its SF Symbol in its ink, in its frame (the whole frame is
///   the button), its title hidden but read by VoiceOver: a close button.
/// - A tab bar is the system's (`TabView`), each tab its title and SF Symbol, Roc's chosen tab
///   showing; what stands above every tab sits in its top safe area, pushing each tab down; the
///   app's rounded face and tint cover it all, and each page fills its tab on the app's background.
///   A page is drawn again only when what it shows changed, so a turn that changes one tab skips
///   the others.
/// - `data-testid` is the accessibility identifier UI tests find a control by.
/// - A frame wider or taller than its view lines the view up leading and centred along the
///   height; a vertical stack sits in its frame as it lines up its children (centred, or
///   leading), and a button's title is centred in its frame, as SwiftUI's own are.
/// - A view of the app's own is what its Swift draws (`NativeViews`), in its frame. A drawing is a
///   `Canvas` as large as fits its room in its plan's proportions (`RocDrawing`).
/// - An alert is the system's alert (title, message, the action in red, then cancel), up while
///   Roc holds it: either button tells Roc, whose turn takes it away. SwiftUI does not pass its
///   test id on to the alert's buttons, so tests find those by their words.
struct RocScreen: View {
    /// What the screen shows, in order.
    let children: [RocChild]
    /// The moves Roc asks of the screen, if the app asks any (`Effect.focus` and the like).
    var moves: ScreenMoves?
    /// The app's own views, if it has any (`Draw.native`).
    var natives: NativeViews?
    /// Where each tap and keystroke goes, with its route and payload.
    let event: @MainActor (Route, [UInt8]) -> Void

    /// The children, stacked, presenting the sheet among them.
    var body: some View {
        // One view, so a tab takes the screen as one tab, and its sheet has a view to present from.
        ZStack {
            ForEach(children) { child in RocElementView(child: child, event: event) }
        }
        .presenting(children, event: event)
        .environment(moves)
        .environment(\.nativeViews, natives ?? around)
    }

    /// A page's screen is inside the app's, whose own views are its too.
    @Environment(\.nativeViews) private var around
}

struct RocElementView: View {
    /// The element to show.
    let child: RocChild
    /// Where its taps and keystrokes go.
    let event: @MainActor (Route, [UInt8]) -> Void
    @Environment(\.lineHeight) private var lineHeight

    /// The element as its kind draws it.
    var body: some View {
        switch child.element {
        case .vstack(let props, let children):
            props.stack {
                ForEach(children) { child in
                    RocElementView(child: child, event: event)
                        .placed(props.alignment)
                        .along(props.distribution, .vertical)
                }
            }
            .padding(props.padding.swiftUI)
            .roc(props.frame, aligned: props.alignment.horizontal)
            .presenting(children, event: event)
        case .hstack(let props, let children):
            props.stack {
                ForEach(children) { child in
                    RocElementView(child: child, event: event)
                        .along(props.distribution, .horizontal)
                }
            }
            .fixedSize(horizontal: false, vertical: lineHeight == .needed)
            .padding(props.padding.swiftUI)
            .roc(props.frame)
            .presenting(children, event: event)
        case .box(let props, let children):
            ZStack(alignment: Alignment(horizontal: props.alignment.swiftUI, vertical: .center)) {
                ForEach(children) { child in RocElementView(child: child, event: event) }
            }
            .padding(props.padding.swiftUI)
            .roc(props.frame, aligned: props.alignment.swiftUI)
            .background { props.filled }
            .background { props.behind }
            .overlay { props.outline }
            .opacity(props.opacity)
            .spokenAsOne(props.spoken)
            .testID(props.testID)
            .presenting(children, event: event)
        case .layered(let behind, let front):
            RocElementView(child: front, event: event)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background { RocElementView(child: behind, event: event).ignoresSafeArea() }
                .presenting([behind, front], event: event)
        case .scroll(let props, let children):
            RocScroll(props: props, children: children, event: event)
        case .text(let props, let text):
            RocText(props: props, text: text)
        case .button(let props, let title, let tap):
            RocButton(props: props, title: title) { event(tap, tapPayload) }
                .disabled(props.enabled.disabled)
        case .textArea(let props, let text, let change):
            RocTextArea(key: child.id, props: props, text: text) { event(change, Array($0.utf8)) }
                .testID(props.testID)
        case .toggle(let props, let title, let isOn, let change):
            ToggleBound(props: props, title: title, value: isOn) {
                event(change, Array(($0 ? RocFlag.on : .off).rawValue.utf8))
            }
            .testID(props.testID)
        case .segmented(let props, let change):
            switch props.style {
            case .colored(let choices, let colors):
                CapsuleChoices(
                    choices: choices.map { CapsuleChoices.Choice(value: $0.title, title: $0.title, label: $0.label) },
                    colors: CapsuleColors(
                        chosenFill: colors.chosenFill.color, chosenInk: colors.chosenInk.color,
                        fill: colors.fill.color, ink: colors.ink.color)
                ) { event(change, Array($0.utf8)) }
                .roc(props.frame)
                .testID(props.testID)
            case .native(let name, let choices):
                RocPicker(name: name, choices: choices) { event(change, Array($0.utf8)) }
                    .roc(props.frame)
                    .testID(props.testID)
            }
        case .chart(let props, let plots):
            RocChart(props: props, plots: plots)
        case .spacer(let props):
            props.spacer()
        case .control(let any, let children):
            any.control.any(RocChildren(children: children, event: event)) { route, word in
                event(route, Array(word.utf8))
            }
        case .row(let props, let children, let select):
            Button {
                event(select, [])
            } label: {
                HStack(alignment: props.alignment.swiftUI, spacing: props.spacing?.swiftUI) {
                    ForEach(children) { child in RocElementView(child: child, event: event) }
                }
                .padding(props.padding.swiftUI)
                .roc(props.frame)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .spoken(props.spoken)
            .testID(props.testID)
            .presenting(children, event: event)
        case .navigation(let root, let pushed, let back):
            RocNavigation(root: root, pushed: pushed, back: back, event: event)
        case .more(let shown):
            // Nothing to see: it tells Roc when the list's end scrolls into view, to mount more.
            Color.clear
                .frame(height: 1)
                .onScrollVisibilityChange(threshold: 0.01) { visible in
                    if visible { event(shown, []) }
                }
                .accessibilityHidden(true)
        case .swipe(let props, let content, let left, let right, let down):
            RocSwipe(props: props, down: Falls(down, event: event)) { side in
                event(side == .left ? left : right, [])
            } content: {
                Alone(child: content, event: event)
            }
            .testID(props.testID)
        case .sheet:
            // Its level presents it (`presenting`); here it only keeps its place, zero-sized, as
            // the view that presented it did.
            Color.clear.frame(width: 0, height: 0)
        case .alert(let props, let confirm, let cancel):
            RocAlert(props: props, confirm: { event(confirm, []) }, cancel: { event(cancel, []) })
        case .day(let face, let seconds, .alone):
            Text(dayWords(seconds)).faced(face)
        case .day(let face, let seconds, .after(let lead)):
            Text(lead + dayWords(seconds)).faced(face)
        case .symbol(let props):
            // Roc sends a symbol nothing for VoiceOver to say: the words beside it, or the box
            // around it, say what it means.
            props.image()
                .font(.system(props.style.swiftUI, weight: props.weight?.swiftUI))
                .foregroundStyle(props.color.color)
                .accessibilityHidden(true)
        case .clock(let face, let clock):
            TimelineView(.periodic(from: clock.second, by: 1)) { context in
                Text(ClockWords.of(clock.seconds(at: context.date))).faced(face)
            }
        case .named(let name, let content):
            Alone(child: content, event: event)
                .environment(\.part, PartName(name: name))
                .id(PartName(name: name))
        case .longList(let count, let from, let children, let rows):
            RocLongList(
                count: count, from: from, children: children,
                rows: { event(rows, Array("\($0.lowerBound),\($0.upperBound)".utf8)) },
                row: { Alone(child: $0, event: event) })
        case .until(let seconds, let content):
            // Checked each second from when it is drawn. A
            // timeline is first drawn at its schedule's first date, so `.explicit([end])` never
            // showed the child, and `.explicit([.now, end])` never reached the end.
            TimelineView(.periodic(from: .now, by: 1)) { context in
                if context.date.unixSeconds < seconds { Alone(child: content, event: event) }
            }
        case .decimalField(let props, let range, let number, let change):
            RocDecimalField(props: props, range: range, number: number) { event(change, Array($0.utf8)) }
                .testID(props.testID)
        case .native(let props, let said):
            RocNativeView(props: props, say: saying(to: said))
                .roc(props.frame)
                .testID(props.testID)
        case .drawing(let props, let shapes, let hears):
            RocDrawing(props: props, shapes: shapes, hears: hears) { route, spot in
                event(route, Array("\(spot.x),\(spot.y)".utf8))
            }
            .spokenAsOne(props.spoken)
            .testID(props.testID)
        case .tabBar(let props, let above, let tabs):
            RocTabBar(props: props, above: above, tabs: tabs, event: event)
        }
    }

    /// Sends what a view of the app's own says to `route`, if Roc hears it.
    private func saying(to route: Route?) -> @MainActor (String) -> Void {
        { words in if let route { event(route, Array(words.utf8)) } }
    }
}

/// A sheet Roc holds, known by its node: what its level presents.
private struct HeldSheet: Identifiable {
    /// The sheet's node.
    let id: RocViews.Key
    /// Its padding, fill and height.
    let props: SheetProps
    /// What it shows.
    let content: RocChild
    /// Where a swipe away goes.
    let dismiss: Route
}

extension RocChild {
    var isSheet: Bool {
        if case .sheet = element { true } else { false }
    }

    /// Whether it is several views to SwiftUI, each of which is given what is asked of it: a `Group`, or one modified.
    var isSeveral: Bool {
        guard case .control(let control, let children) = element else { return false }
        return control.isSeveral || control.isModifier && children.first?.isSeveral == true
    }

    /// The sheets its level presents: itself, if it is one, and those a control among the level's children
    /// holds, unless it is closed. What a modifier holds beside the view it is of (a popover's views) is a level of
    /// its own.
    fileprivate var sheets: [HeldSheet] {
        switch element {
        case .sheet(let props, let content, let dismiss):
            [HeldSheet(id: id, props: props, content: content, dismiss: dismiss)]
        case .control(let control, _) where control.isClosed: []
        case .control(let control, let children):
            control.isModifier ? children.first?.sheets ?? [] : children.flatMap(\.sheets)
        default: []
        }
    }
}

/// A child that presents its level's sheets: its own where it is the only one. They are presented from behind it, so
/// that it is laid out as it is anywhere; what is several views is first made one.
struct Alone: View {
    let child: RocChild
    /// The level's children, if there are others.
    var sheets: [RocChild]?
    let event: @MainActor (Route, [UInt8]) -> Void

    var body: some View {
        let drawn = RocElementView(child: child, event: event)
        if child.isSeveral {
            VStack { drawn }.background { presenter }
        } else if case .control = child.element {
            drawn.background { presenter }
        } else if sheets != nil {
            drawn.background { presenter }
        } else if child.isSheet {
            SheetPresenter(sheets: [child], event: event)
        } else {
            drawn
        }
    }

    private var presenter: some View { SheetPresenter(sheets: sheets ?? [child], event: event) }
}

/// Presents the sheets `sheets` hold, and shows nothing itself.
struct SheetPresenter: View {
    let sheets: [RocChild]
    let event: @MainActor (Route, [UInt8]) -> Void

    var body: some View {
        Color.clear.frame(width: 0, height: 0).accessibilityHidden(true).presenting(sheets, event: event)
    }
}

extension View {
    /// Presents the sheet among `children` (the last, if Roc holds more than one at a level),
    /// shown while Roc holds it. Roc taking it away dismisses it without an event; a swipe away
    /// tells Roc (`dismiss`).
    ///
    /// Every sheet of a level goes through this one `sheet(item:)`, keyed by the sheet's node, so
    /// when one batch takes a sheet away and adds another in its place, SwiftUI dismisses the old
    /// one before it presents the new.
    /// A sheet of its own each would ask UIKit to present while it is still dismissing, which it
    /// can drop, never to try again.
    fileprivate func presenting(_ children: [RocChild], event: @escaping @MainActor (Route, [UInt8]) -> Void)
        -> some View
    {
        let held = children.flatMap(\.sheets).last
        return sheet(
            item: Binding(
                get: { held },
                set: { shown in if shown == nil, let held { event(held.dismiss, []) } })
        ) { sheet in
            Alone(child: sheet.content, event: event)
                .padding(sheet.props.padding.swiftUI)
                .frame(maxHeight: .infinity, alignment: .top)
                .background(sheet.props.fill.color)
                .presentationDetents([sheet.props.detent.swiftUI])
        }
    }
}

/// A text in its look: its letters as far apart as it says, in its face, known to UI tests by
/// its test id.
private struct RocText: View {
    /// Its face and letter spacing.
    let props: TextProps
    /// Its words.
    let text: String

    /// The text in its look.
    var body: some View {
        Text(text)
            .kerning(props.kerning)
            .faced(props.face)
    }
}

extension Text {
    /// In `face`'s font and colour, its lines as its overflow says, in its frame, known to UI
    /// tests by its test id (a text, a day or a clock).
    @MainActor
    fileprivate func faced(_ face: TextFace) -> some View {
        font(face.swiftFont)
            .foregroundStyle(face.color.color)
            .fit(face.overflow)
            .roc(face.frame)
            .testID(face.testID)
    }
}

/// A root page with pages pushed over it. Roc pushing a page lengthens the path; the person
/// going back shortens it, which tells Roc (`back`, once for each page gone).
private struct RocNavigation: View {
    /// The page under every pushed one.
    let root: RocChild
    /// The pages pushed over the root, in order.
    let pushed: [RocChild]
    /// Where going back goes, once for each page gone.
    let back: Route
    /// Where taps and keystrokes go.
    let event: @MainActor (Route, [UInt8]) -> Void

    /// A navigation stack of the root and the pages pushed over it.
    var body: some View {
        NavigationStack(
            path: Binding(
                get: { Array(pushed.indices) },
                // Only Roc grows the path (no view here pushes a value), so a set path is only
                // ever the person going back: one `back` for each page gone.
                set: { path in for _ in path.count..<pushed.count { event(back, []) } })
        ) {
            Alone(child: root, event: event)
                .navigationDestination(for: Int.self) { page in
                    // A page Roc has taken away is no longer in the path SwiftUI asks for.
                    if pushed.indices.contains(page) { Alone(child: pushed[page], event: event) }
                }
        }
    }
}

/// A scroll that keeps its focused text area in view: when one takes focus, and when the
/// keyboard's rise (or any change of the room shown) moves the bottom edge, it scrolls to it.
private struct RocScroll: View {
    /// Its spacing, padding and frame.
    let props: ScrollProps
    /// What it scrolls, in order.
    let children: [RocChild]
    /// Where taps and keystrokes go.
    let event: @MainActor (Route, [UInt8]) -> Void
    /// The text area with focus in this scroll, if one has it.
    @State private var focused: RocViews.Key?

    /// The children in a scroll view that keeps the focused text area in view.
    var body: some View {
        ScrollViewReader { proxy in
            props.scroll {
                VStack(spacing: props.spacing?.swiftUI) {
                    ForEach(children) { child in RocElementView(child: child, event: event) }
                }
                .padding(props.padding.swiftUI)
                .presenting(children, event: event)
            }
            .onPreferenceChange(FocusedTextArea.self) { key in
                // SwiftUI calls this on the main thread; its signature is not main-actor isolated.
                MainActor.assumeIsolated { focused = key }
            }
            .scrolledByName(proxy)
            .onChange(of: focused) { reveal(proxy) }
            .onScrollGeometryChange(for: CGFloat.self, of: { $0.contentInsets.bottom }) { _, _ in reveal(proxy) }
        }
        .roc(props.frame)
    }

    private func reveal(_ proxy: ScrollViewProxy) {
        guard let focused else { return }
        withAnimation { proxy.scrollTo(focused, anchor: .center) }
    }
}

/// The text area that has focus, by its key (none if no text area has it).
private struct FocusedTextArea: PreferenceKey {
    /// No text area has focus.
    static let defaultValue: RocViews.Key? = nil

    /// The first text area with focus.
    static func reduce(value: inout RocViews.Key?, nextValue: () -> RocViews.Key?) {
        value = value ?? nextValue()
    }
}

/// A text area, which tells the scroll it is in (`FocusedTextArea`) when it has focus.
///
/// It sends Roc each change of its text once, through the generated `TextAreaBound` and its
/// `Binding.roc`, whose doc says why a write of what the field shows is not sent, and the rule of
/// Roc's screens that relies on: after an edit, Roc's text either changes or becomes exactly what
/// was typed (`Draw.text_area`). A screen that refuses or filters an edit breaks it.
///
/// Internal, not private, so a test can host it alone and count what it sends.
struct RocTextArea: View {
    /// The text area's node, by which its scroll finds it.
    let key: RocViews.Key
    /// Its placeholder, lines and frame.
    let props: TextAreaProps
    /// Roc's text.
    let text: String
    /// Called with each change of the text.
    let input: @MainActor (String) -> Void
    @FocusState private var focused: Bool

    /// A vertical text field showing Roc's text, or what was typed since.
    var body: some View {
        TextAreaBound(props: props, value: text, send: input)
            .lineLimit(props.lines)
            .focusedByName($focused)
            .id(key)
            .preference(key: FocusedTextArea.self, value: focused ? key : nil)
            .roc(props.frame)
    }
}

/// A button as its bezel draws it.
private struct RocButton: View {
    /// Its bezel, role, frame and test id.
    let props: ButtonProps
    /// Its title.
    let title: String
    /// Called on a tap, on the main actor, as SwiftUI's `Button` calls its `action`.
    let tap: @MainActor () -> Void

    /// The button in its bezel.
    var body: some View {
        switch props.bezel {
        case .pill(let fill, let ink, .large(.none)):
            // The pill fills what its frame allows: all the width, or its own.
            props.button(title, action: tap)
                .buttonStyle(PillButtonStyle(fill: fill.color, text: ink.color))
                .pillWidth(props.frame.width)
                .roc(props.frame, aligned: .center)
                .testID(props.testID)
        case .pill(let fill, let ink, .large(.symbol(let symbol))):
            props.button(action: tap) { Label(title, systemImage: symbol) }
                .buttonStyle(PillButtonStyle(fill: fill.color, text: ink.color))
                .pillWidth(props.frame.width)
                .roc(props.frame, aligned: .center)
                .testID(props.testID)
        case .pill(let fill, let ink, .regular):
            // A header's action: a subheadline on a capsule 44 points high, as wide as its title, or as
            // its frame if that fills. The capsule is the label's, so all of it hears the tap.
            let fills = props.frame.width == .fill
            props.button(action: tap) {
                Text(title)
                    .font(.system(.subheadline, design: .rounded, weight: .bold))
                    .lineLimit(fills ? 1 : nil)
                    .minimumScaleFactor(fills ? 0.8 : 1)
                    .padding(.horizontal, fills ? 10 : 18)
                    .frame(maxWidth: fills ? .infinity : nil, minHeight: 44)
                    .foregroundStyle(ink.color)
                    .background(fill.color, in: Capsule())
                    .contentShape(Capsule())
            }
            .noBezelOfItsOwn()
            .roc(props.frame, aligned: .center)
            .testID(props.testID)
        case .borderless(.color(let ink)):
            props.button(title, action: tap)
                .buttonStyle(.borderless)
                .foregroundStyle(ink.color)
                .roc(props.frame, aligned: .center)
                .testID(props.testID)
        case .borderless(.tint):
            props.button(title, action: tap)
                .buttonStyle(.borderless)
                .roc(props.frame, aligned: .center)
                .testID(props.testID)
        case .borderlessHeadline:
            props.button(title, action: tap)
                .font(.system(.headline, design: .rounded, weight: .bold))
                .buttonStyle(.borderless)
                .roc(props.frame, aligned: .center)
                .testID(props.testID)
        case .capsuleIcon(let fill, let ink, let symbol):
            props.button(action: tap) {
                Image(systemName: symbol)
                    .font(.system(.title3, design: .rounded, weight: .bold))
                    .frame(width: 48, height: 44)
                    .background(fill.color, in: Capsule())
                    .foregroundStyle(ink.color)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(title)
            .roc(props.frame, aligned: .center)
            .testID(props.testID)
        case .borderlessIcon(let ink, let symbol):
            // A close button: the symbol in its frame, inside the
            // label (so the whole frame is the button), in the ink; VoiceOver reads the title.
            props.button(action: tap) {
                Image(systemName: symbol).roc(props.frame, aligned: .center)
            }
            .noBezelOfItsOwn()
            .foregroundStyle(ink.color)
            .accessibilityLabel(title)
            .testID(props.testID)
        }
    }
}

extension View {
    /// Buttons without the bezel a Mac gives each by itself, which an iPhone does not.
    fileprivate func noBezelOfItsOwn() -> some View {
        #if os(iOS)
            self
        #else
            buttonStyle(.borderless)
        #endif
    }
}

/// A one-line field for a decimal number, its digits trailing. It keeps what the person typed
/// while Roc holds the number that reads as (so `12,` stays), and shows Roc's number otherwise;
/// each keystroke sends the number typed as Roc writes a `Dec` (`1200.5`) if the field's range
/// holds it, or nothing.
private struct RocDecimalField: View {
    /// Its placeholder, font and frame.
    let props: DecimalFieldProps
    /// The numbers the field may send.
    let range: FieldRange
    /// Roc's number.
    let number: FieldNumber
    /// Called on each keystroke with what to send Roc: the number typed, or nothing.
    let change: (String) -> Void
    @State private var showing: DecimalFieldShown = .rocs
    @FocusState private var focused: Bool

    /// A one-line field, its digits trailing.
    var body: some View {
        TextField(props.placeholder.text, text: Binding(get: { shown }, set: send))
            .numbers(belowZero: range.reachesBelowZero)
            .focusedByName($focused)
            .multilineTextAlignment(.trailing)
            .font(props.font.swift(weight: props.weight, design: props.design))
            .roc(props.frame)
    }

    private var shown: String { showing.text(number, in: range) }

    private func send(_ text: String) {
        guard text != shown else { return }
        showing = .typed(text)
        change(FieldNumber(parsing: text, in: range).sent)
    }
}

extension View {
    /// A phone's keyboard for a number: the decimal pad, unless it may be below zero, which needs a
    /// minus key the pad does not have. A Mac has its own keyboard.
    fileprivate func numbers(belowZero: Bool) -> some View {
        #if os(iOS)
            keyboardType(belowZero ? .numbersAndPunctuation : .decimalPad)
        #else
            self
        #endif
    }
}

/// What a decimal field shows: Roc's number, or what the person typed, kept while Roc holds the
/// number it reads as.
enum DecimalFieldShown: Equatable {
    /// Roc's number.
    case rocs
    /// What the person typed.
    case typed(String)

    /// The field's text while Roc holds `number`, in a field of `range`: what was typed if it
    /// reads as `number` (so `12,` stays), otherwise `number` in `locale`'s way.
    func text(_ number: FieldNumber, in range: FieldRange, locale: Locale = .current) -> String {
        switch (self, number) {
        case (.typed(let typed), _) where FieldNumber(parsing: typed, in: range, locale: locale) == number: typed
        case (.typed, .empty), (.rocs, .empty): ""
        case (.typed, .number(let held)), (.rocs, .number(let held)): FieldNumber.text(held, locale: locale)
        }
    }
}

// MARK: Looks in SwiftUI

extension View {
    // Each look adds a modifier only where it changes something: a no-op frame around a
    // `Spacer` would hide it from its stack, which then shares out the room as if it were not one.

    /// `frame` as SwiftUI frames, the content lined up `aligned` across the width (leading,
    /// unless the view says otherwise: a vertical stack as it lines up its children, a button's
    /// title centred) and centred along the height.
    fileprivate func roc(_ frame: Frame, aligned: HorizontalAlignment = .leading) -> some View {
        let alignment = Alignment(horizontal: aligned, vertical: .center)
        return width(frame.width, alignment).height(frame.height, alignment)
    }

    @ViewBuilder
    private func width(_ length: Length, _ alignment: Alignment) -> some View {
        switch length {
        case .auto: self
        case .fill: frame(maxWidth: .infinity, alignment: alignment)
        case .fixed(let points): frame(width: points)
        case .atLeast(let points): frame(minWidth: points, alignment: alignment)
        }
    }

    @ViewBuilder
    private func height(_ length: Length, _ alignment: Alignment) -> some View {
        switch length {
        case .auto: self
        case .fill: frame(maxHeight: .infinity, alignment: alignment)
        case .fixed(let points): frame(height: points)
        case .atLeast(let points): frame(minHeight: points, alignment: alignment)
        }
    }

    /// A pill (whose style fills the width it is offered) as wide as its frame allows: all the
    /// room, or its own width.
    @ViewBuilder
    fileprivate func pillWidth(_ length: Length) -> some View {
        switch length {
        case .fill, .fixed: self
        case .auto, .atLeast: fixedSize(horizontal: true, vertical: false)
        }
    }

    /// A vertical stack's child, lined up across: `fill` gives it the stack's width.
    @ViewBuilder
    fileprivate func placed(_ align: HorizontalAlign) -> some View {
        switch align {
        case .leading, .center: self
        case .fill: frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    /// A stack's child along the stack: its own size, or an equal share (each child takes all
    /// it is offered, so the stack sizes them alike).
    @ViewBuilder
    fileprivate func along(_ distribution: Distribution, _ axis: Axis) -> some View {
        switch (distribution, axis) {
        case (.gravity, _): self
        case (.fillEqually, .horizontal): frame(maxWidth: .infinity)
        case (.fillEqually, .vertical): frame(maxHeight: .infinity)
        }
    }

    /// What VoiceOver reads for a row: what it shows, or its own words.
    @ViewBuilder
    fileprivate func spoken(_ spoken: Spoken) -> some View {
        switch spoken {
        case .asShown: self
        case .spoken(let words): accessibilityLabel(words)
        }
    }

    /// What VoiceOver reads for a box: each thing in it, or one element saying its own words
    /// (what is inside is not read on its own).
    @ViewBuilder
    fileprivate func spokenAsOne(_ spoken: Spoken) -> some View {
        switch spoken {
        case .asShown: self
        case .spoken(let words): accessibilityElement(children: .ignore).accessibilityLabel(words)
        }
    }

    /// A text's lines: one, its tail truncated; as many as it needs (its horizontal stack takes
    /// their height); or one, scaled down to fit as far as its smallest scale; or one as wide as
    /// its text, which takes its width before anything beside it does.
    @ViewBuilder
    fileprivate func fit(_ overflow: Overflow) -> some View {
        switch overflow {
        case .truncateTail: lineLimit(1)
        case .wrap: lineLimit(Int?.none)
        case .shrink(let scale): lineLimit(1).minimumScaleFactor(scale.fraction)
        case .whole: lineLimit(1).fixedSize(horizontal: true, vertical: false)
        }
    }

    @ViewBuilder
    fileprivate func testID(_ id: TestID) -> some View {
        switch id {
        case .untested: self
        case .tested(let name): accessibilityIdentifier(name)
        }
    }
}

extension RocColor {
    /// The colour in SwiftUI. Internal, not fileprivate, for `RocDrawing`.
    var color: Color {
        switch self {
        case .label: .primary
        case .clear: .clear
        case .adaptive(let light, let dark):
            Color(light: light, dark: dark)
        case .translucent(let light, let dark, let opacity):
            RocColor.adaptive(light: light, dark: dark).color.opacity(opacity.fraction)
        }
    }
}

extension Color {
    /// `0xRRGGBB` in light and in dark appearance.
    fileprivate init(light: UInt32, dark: UInt32) {
        #if os(iOS)
            self.init(uiColor: UIColor { $0.userInterfaceStyle == .dark ? UIColor(rgb: dark) : UIColor(rgb: light) })
        #else
            self.init(
                nsColor: NSColor(name: nil) { appearance in
                    appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
                        ? PlatformColor(rgb: dark) : PlatformColor(rgb: light)
                })
        #endif
    }
}

#if os(iOS)
    private typealias PlatformColor = UIColor
#else
    private typealias PlatformColor = NSColor
#endif

extension PlatformColor {
    /// `0xRRGGBB`, opaque, in sRGB.
    fileprivate convenience init(rgb: UInt32) {
        let (red, green, blue) = ((rgb >> 16) & 0xff, (rgb >> 8) & 0xff, rgb & 0xff)
        #if os(iOS)
            self.init(red: CGFloat(red) / 255, green: CGFloat(green) / 255, blue: CGFloat(blue) / 255, alpha: 1)
        #else
            self.init(srgbRed: CGFloat(red) / 255, green: CGFloat(green) / 255, blue: CGFloat(blue) / 255, alpha: 1)
        #endif
    }
}

/// How a clock's time reads (`1:24`): the app's words, which the host does not pick. The app
/// gives them in an extension of its own, `static func of(_ seconds: Int) -> String`, as it
/// gives `MemoChecks.checking(named:)` (packages/view/host); a clock does not compile without it.
enum ClockWords {}

/// The day `unixSeconds` falls on, as the phone words it (`Mon 30 Nov`).
private func dayWords(_ unixSeconds: Int64) -> String {
    Date(unixSeconds: unixSeconds).formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated))
}

extension Counting {
    /// The whole seconds shown at `date`: since the start, or left until the end, rounded up;
    /// never below none.
    func seconds(at date: Date) -> Int {
        switch self {
        case .since(let start): max(0, Int(date.unixSeconds - start))
        case .until(let end): max(0, Int((Date(unixSeconds: end).timeIntervalSince(date)).rounded(.up)))
        }
    }

    /// The second the clock counts from or to, so that it ticks as each whole second passes.
    fileprivate var second: Date {
        switch self {
        case .since(let start): Date(unixSeconds: start)
        case .until(let end): Date(unixSeconds: end)
        }
    }
}

extension BoxProps {
    /// The box's border on its shape.
    @ViewBuilder fileprivate var outline: some View {
        switch radius {
        case .square: border.drawn(on: Rectangle())
        case .points(let radius): border.drawn(on: RoundedRectangle(cornerRadius: radius, style: .continuous))
        case .capsule: border.drawn(on: Capsule())
        }
    }
}

extension Border {
    /// A line or 5-point dashes inside `shape`'s edge, or a line centred on it.
    @ViewBuilder fileprivate func drawn(on shape: some InsettableShape) -> some View {
        switch self {
        case .none: EmptyView()
        case .line(let color, let width): shape.strokeBorder(color.color, lineWidth: width)
        case .dashed(let color, let width):
            shape.strokeBorder(color.color, style: StrokeStyle(lineWidth: width, dash: [5]))
        case .outline(let color, let width): shape.stroke(color.color, lineWidth: width)
        }
    }
}

/// How tall a horizontal stack is: as tall as its children need, or cut to the room it is offered.
private enum LineHeight {
    /// As tall as its children need.
    case needed
    /// Cut to the room it is offered.
    case offered
}

extension EnvironmentValues {
    /// How tall a horizontal stack is: what it needs everywhere but above the tabs.
    @Entry fileprivate var lineHeight: LineHeight = .needed
}

extension BoxProps {
    /// What is behind the box, seen through its shape.
    @ViewBuilder fileprivate var behind: some View {
        switch backdrop {
        case .frosted: shape.fill(.regularMaterial)
        case nil: EmptyView()
        }
    }

    /// The box's fill on its shape: a square box's (a screen's background) reaches under the safe
    /// areas where it meets them; a rounded box's or a capsule's stays within them.
    @ViewBuilder fileprivate var filled: some View {
        switch radius {
        case .square: shape.fill(fill.color).ignoresSafeArea()
        case .points, .capsule: shape.fill(fill.color)
        }
    }

    /// A rectangle, a continuous rounded rectangle of the box's radius, or a capsule.
    fileprivate var shape: AnyShape {
        switch radius {
        case .square: AnyShape(Rectangle())
        case .points(let radius): AnyShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
        case .capsule: AnyShape(Capsule())
        }
    }
}

extension HorizontalAlign {
    /// SwiftUI's alignment across: `fill` lines up at the leading edge. Internal, not fileprivate:
    /// the generated vstack feeds it to `VStack` (rule 13).
    var horizontal: HorizontalAlignment {
        switch self {
        case .leading, .fill: .leading
        case .center: .center
        }
    }
}

extension TextFace {
    fileprivate var swiftFont: Font { font.swift(weight: weight, design: design) }
}

extension FontSize {
    /// The font in `weight` and `design`: a text style at its own size, or fixed points.
    fileprivate func swift(weight: Weight?, design: Design) -> Font {
        let face: Font =
            switch self {
            case .style(let style): .system(style.swiftUI, design: design.font, weight: weight?.swiftUI)
            case .fixed(let points): .system(size: points, weight: weight?.swiftUI, design: design.font)
            }
        return design.figures(of: face)
    }
}

extension Design {
    /// `nil` is the system's own design.
    fileprivate var font: Font.Design? {
        switch self {
        case .proportional: nil
        case .rounded, .roundedMonospacedDigits: .rounded
        case .monospaced: .monospaced
        }
    }

    /// `face` with this design's digits: each its own width, or all one width.
    fileprivate func figures(of face: Font) -> Font {
        switch self {
        case .proportional, .rounded, .monospaced: face
        case .roundedMonospacedDigits: face.monospacedDigit()
        }
    }
}

extension Placeholder {
    /// The words shown while the field is empty; none when there is no placeholder. Internal, not
    /// fileprivate: the generated text area feeds it to `TextField` (rule 13).
    var text: String {
        switch self {
        case .noPlaceholder: ""
        case .shown(let text): text
        }
    }
}

extension Chosen {
    fileprivate func map<Other>(_ transform: (Choice) -> Other) -> Chosen<Other> {
        Chosen<Other>(before: before.map(transform), chosen: transform(chosen), after: after.map(transform))
    }
}

/// The system's segmented picker over `choices`: the chosen
/// one shown, a tap sending the title tapped.
private struct RocPicker: View {
    /// The picker's title, if it has one.
    let name: ChoiceName
    /// The titles, one of them chosen.
    let choices: Chosen<String>
    /// Called with the title tapped.
    let pick: @MainActor (String) -> Void

    /// A segmented picker over the titles.
    var body: some View {
        Picker(title, selection: Binding(get: { choices.chosen }, set: pick)) {
            ForEach(choices.all, id: \.self) { Text($0).tag($0) }
        }
        .pickerStyle(.segmented)
    }

    private var title: String {
        switch name {
        case .unnamed: ""
        case .named(let text): text
        }
    }
}

/// A chart: each plot over the ones before, days along and values up.
private struct RocChart: View {
    /// Its scale, height, axis labels and test id.
    let props: ChartProps
    /// What it plots, each over the ones before.
    let plots: [ChartPlot]

    /// The chart of every plot.
    var body: some View {
        Chart {
            ForEach(Array(plots.enumerated()), id: \.offset) { _, plot in
                switch plot {
                case .line(let line, let points):
                    ForEach(Array(points.enumerated()), id: \.offset) { _, point in
                        lineMark(line.series, point)
                            .interpolationMethod(line.shape.interpolation)
                            .foregroundStyle(line.color.color)
                    }
                case .dots(let dots, let points):
                    ForEach(Array(points.enumerated()), id: \.offset) { _, point in
                        dot(dots.size, point).foregroundStyle(dots.color.color)
                    }
                }
            }
        }
        .chartYScale(domain: .automatic(includesZero: props.scale.includesZero))
        .frame(height: props.height)
        .testID(props.testID)
    }

    private func lineMark(_ series: ChartSeries, _ point: ChartPoint) -> LineMark {
        switch series {
        case .unnamed:
            LineMark(x: .value(props.xLabel, point.at), y: .value(props.yLabel, point.value))
        case .named(let name):
            LineMark(
                x: .value(props.xLabel, point.at), y: .value(props.yLabel, point.value),
                series: .value("Series", name))
        }
    }

    /// A dot at `point`: Swift Charts' own size, or its area in square points.
    @ChartContentBuilder
    private func dot(_ size: DotSize, _ point: ChartPoint) -> some ChartContent {
        let mark = PointMark(x: .value(props.xLabel, point.at), y: .value(props.yLabel, point.value))
        switch size {
        case .standard: mark
        case .area(let points): mark.symbolSize(CGFloat(points))
        }
    }
}

extension LineShape {
    /// How Swift Charts runs a line of this shape from point to point.
    fileprivate var interpolation: InterpolationMethod {
        switch self {
        case .straight: .linear
        case .steps: .stepEnd
        case .smooth: .monotone
        }
    }
}

extension ChartScale {
    /// Whether the chart's values reach down to zero (Swift Charts' own scale for a line).
    fileprivate var includesZero: Bool {
        switch self {
        case .fromZero: true
        case .fitted: false
        }
    }
}

/// The app's tab bar: the system's tab bar, each tab its title and SF
/// Symbol, Roc's chosen tab showing (a tap tells Roc through the tab's own `select`); what
/// stands above every tab in the top safe area, pushing each down; the app's rounded face and
/// tint over all of it.
private struct RocTabBar: View {
    /// Its background and tint.
    let props: TabBarProps
    /// What stands above every tab.
    let above: RocChild
    /// The tabs, one of them chosen.
    let tabs: Chosen<TabPage>
    /// Where taps and keystrokes go.
    let event: @MainActor (Route, [UInt8]) -> Void

    /// The system's tab view, with what stands above it in its top safe area.
    var body: some View {
        TabView(
            selection: Binding(
                get: { tabs.chosen.title },
                set: { title in
                    // The tags are the tabs' titles, each its own (Roc's parse refuses two alike).
                    if let tab = tabs.all.first(where: { $0.title == title }) { event(tab.select, []) }
                })
        ) {
            ForEach(tabs.all, id: \.title) { tab in
                RocPage(content: tab.content, event: event)
                    .equatable()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(props.background.color)
                    .tabItem { Label(tab.title, systemImage: tab.symbol) }
                    .tag(tab.title)
            }
        }
        .safeAreaInset(edge: .top) { Alone(child: above, event: event).environment(\.lineHeight, .offered) }
        .fontDesign(.rounded)
        .tint(props.tint.color)
    }
}

/// A tab's page: what it shows, as one view, so its sheets have a view to present from (as
/// `RocScreen` is). The event handler is the app's one, which never changes, so two pages are
/// equal when their content is: a turn that changes one tab does not draw the others again.
private struct RocPage: View, Equatable {
    /// What the page shows.
    let content: [RocChild]
    /// The app's one event handler.
    let event: @MainActor (Route, [UInt8]) -> Void

    /// Equal when the content is: the handler never changes.
    nonisolated static func == (lhs: RocPage, rhs: RocPage) -> Bool { lhs.content == rhs.content }

    /// The page as a screen.
    var body: some View { RocScreen(children: content, event: event) }
}

/// A question Roc asks before something that cannot be undone, as the phone's alert: its title
/// and message, the action in red, then Cancel. It is up while Roc holds it. Either button
/// dismisses the alert (UIKit does so on any action, whatever the binding) and tells Roc, whose
/// turn runs inside the tap and takes the question away; so the binding is held up, and the
/// alert goes for good only when Roc's turn has removed it.
private struct RocAlert: View {
    /// Its title, message and button titles.
    let props: AlertProps
    /// Called on the action.
    let confirm: @MainActor () -> Void
    /// Called on Cancel.
    let cancel: @MainActor () -> Void

    /// The alert, up while Roc holds it.
    var body: some View {
        Color.clear
            .frame(width: 0, height: 0)
            .alert(props.title, isPresented: .constant(true)) {
                Button(props.action, role: .destructive, action: confirm)
                Button(props.cancel, role: .cancel, action: cancel)
            } message: {
                Text(props.message)
            }
    }
}
