// A drawing of the app's own shapes on a plan (`ui-drawing`): a floor plan, a board, a map.
import SwiftUI

/// The shapes on their plan, scaled to the room offered in the plan's proportions. What it hears is told as a
/// place on the plan.
/// VoiceOver reads each of its words, or one sentence for it all.
struct RocDrawing: View {
    /// The plan's size, and what VoiceOver reads.
    let props: DrawingProps
    /// The shapes, each over the ones before.
    let shapes: [DrawnShape]
    /// What it hears.
    let hears: DrawingHears
    /// Tells Roc where.
    let tell: @MainActor (Route, Spot) -> Void

    var body: some View {
        let drawn = Canvas { context, size in
            let scale = size.width / props.across
            for shape in shapes { shape.draw(in: context, scale: scale) }
        }
        .aspectRatio(props.across / props.down, contentMode: .fit)
        .accessibilityChildren {
            ForEach(Array(words.enumerated()), id: \.offset) { _, words in Text(words) }
        }
        if hears.tap == nil, hears.hold == nil {
            drawn
        } else {
            GeometryReader { room in
                let scale = props.across / room.size.width
                held(tapped(drawn.contentShape(Rectangle()), scale: scale), scale: scale)
            }
            .aspectRatio(props.across / props.down, contentMode: .fit)
        }
    }

    /// `content`, a tap on it told if Roc hears one; `scale` is how many units of the plan a point is.
    @ViewBuilder
    private func tapped(_ content: some View, scale: Double) -> some View {
        if let tap = hears.tap {
            content.onTapGesture { place in tell(tap, Spot(place, scale: scale)) }
        } else {
            content
        }
    }

    /// `content`, a finger held still on it told if Roc hears one.
    @ViewBuilder
    private func held(_ content: some View, scale: Double) -> some View {
        if let hold = hears.hold {
            content.modifier(Hold(scale: scale) { tell(hold, $0) })
        } else {
            content
        }
    }

    private var words: [String] {
        shapes.compactMap { if case .words(let words, _, _, _, _) = $0 { words } else { nil } }
    }
}

extension Spot {
    /// The unit of the plan at `place`, a point being `scale` units.
    fileprivate init(_ place: CGPoint, scale: Double) {
        self.init(x: Int64((place.x * scale).rounded()), y: Int64((place.y * scale).rounded()))
    }
}

#if os(iOS)
    /// A finger held still for a moment, told once, while it is still down. The system's own recognizer: a scroll
    /// round the drawing goes on as ever, which SwiftUI's long press with its place would stop.
    private struct Finger: UIGestureRecognizerRepresentable {
        /// How many units of the plan a point is.
        let scale: Double
        let held: @MainActor (Spot) -> Void

        func makeUIGestureRecognizer(context: Context) -> UILongPressGestureRecognizer {
            UILongPressGestureRecognizer()
        }

        func handleUIGestureRecognizerAction(_ recognizer: UILongPressGestureRecognizer, context: Context) {
            guard recognizer.state == .began else { return }
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
            held(Spot(context.converter.localLocation, scale: scale))
        }
    }

    private struct Hold: ViewModifier {
        /// How many units of the plan a point is.
        let scale: Double
        let held: @MainActor (Spot) -> Void

        func body(content: Content) -> some View {
            content.gesture(Finger(scale: scale, held: held))
        }
    }
#else
    /// The mouse held still for a moment, told once. Told where by the pointer, since a long press does not say, and
    /// the system's own recognizer is not there for SwiftUI before macOS 26.
    private struct Hold: ViewModifier {
        /// How many units of the plan a point is.
        let scale: Double
        let held: @MainActor (Spot) -> Void
        @State private var pointer = HoverPhase.ended

        func body(content: Content) -> some View {
            content
                .onContinuousHover { pointer = $0 }
                .onLongPressGesture {
                    if case .active(let place) = pointer { held(Spot(place, scale: scale)) }
                }
        }
    }
#endif

extension DrawnShape {
    /// Draws the shape in `context`, a unit of the plan being `scale` points.
    fileprivate func draw(in context: GraphicsContext, scale: Double) {
        func point(_ spot: Spot) -> CGPoint { CGPoint(x: Double(spot.x) * scale, y: Double(spot.y) * scale) }
        func outline(_ spots: [Spot], closed: Bool) -> Path {
            Path { path in
                path.addLines(spots.map(point))
                if closed { path.closeSubpath() }
            }
        }
        switch self {
        case .area(let corners, let fill):
            context.fill(outline(corners, closed: true), with: .color(fill.color))
        case .path(let through, let ends, let color, let width, let look):
            context.stroke(
                outline(through, closed: ends == .closed), with: .color(color.color),
                style: StrokeStyle(
                    lineWidth: width, lineCap: .round, lineJoin: .round,
                    dash: look == .dashed ? [width * 3, width * 3] : []))
        case .squares(let centres, let side, let fill):
            // One path, so that no line shows between two that touch.
            let half = side / 2
            context.fill(
                Path { path in
                    for centre in centres {
                        path.addRect(
                            CGRect(
                                x: (Double(centre.x) - half) * scale, y: (Double(centre.y) - half) * scale,
                                width: side * scale, height: side * scale))
                    }
                }, with: .color(fill.color))
        case .dots(let centres, let radius, let fill):
            context.fill(
                Path { path in
                    for centre in centres {
                        let at = point(centre)
                        path.addEllipse(
                            in: CGRect(x: at.x - radius, y: at.y - radius, width: radius * 2, height: radius * 2))
                    }
                }, with: .color(fill.color))
        case .words(let words, let at, let style, let weight, let color):
            context.draw(
                Text(words).font(.system(style.swiftUI, weight: weight?.swiftUI)).foregroundStyle(color.color),
                at: point(at))
        }
    }
}
