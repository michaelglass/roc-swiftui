// The card a person swipes away (`ui-swipe`).
import SwiftUI

/// Content that follows a sideways drag, and one down when that is a way off too (`Falls`). SwiftUI
/// alone moves it: Roc hears nothing until it is let go, and then only a swipe (`SwipeSide`), once
/// the card is off the screen; anything less springs back. Any other drag is a scroll's, around the
/// card or in it (`CardPan`). VoiceOver reads the content as one element with an action for each way.
struct RocSwipe<Content: View>: View {
    /// The side's names, for VoiceOver.
    let props: SwipeProps
    /// What a drag down does, if it takes the card.
    let down: Falls?
    /// Where a swipe goes.
    let send: @MainActor (SwipeSide) -> Void
    /// The card.
    @ViewBuilder let content: Content

    /// What the card is doing.
    private enum Motion: Equatable {
        /// In its place, or springing back to it.
        case resting
        /// Under a finger moving sideways, which has taken it this far.
        case following(CGFloat)
        /// Under a finger moving down, which has taken it this far.
        case falling(CGFloat)
        /// Swiped, on its way off to a side; it hears no other drag.
        case leaving(SwipeSide)
        /// Swiped, on its way off the bottom.
        case fallen
    }

    @State private var motion = Motion.resting
    @State private var width: CGFloat = 0
    @Environment(\.accessibilityReduceMotion) private var still

    /// The card, where the drag has it.
    var body: some View {
        content
            .contentShape(Rectangle())
            .offset(x: offset.width, y: offset.height)
            .onGeometryChange(for: CGFloat.self) {
                $0.size.width
            } action: {
                width = $0
            }
            .cardPan(falls: down != nil, moved: moved)
            .accessibilityElement(children: .combine)
            .accessibilityAction(named: props.left) { send(.left) }
            .accessibilityAction(named: props.right) { send(.right) }
            .accessibilityActions { if let down { Button(down.name) { down.send() } } }
    }

    /// How far from its place the card is, or is on its way to.
    private var offset: CGSize {
        switch motion {
        case .resting: .zero
        case .following(let moved): CGSize(width: moved, height: 0)
        case .falling(let moved): CGSize(width: 0, height: max(moved, 0))
        case .leaving(.left): CGSize(width: -width * 1.5, height: 0)
        case .leaving(.right): CGSize(width: width * 1.5, height: 0)
        // Taller than any iPhone or iPad, so a card anywhere on the screen has left it.
        case .fallen: CGSize(width: 0, height: 1500)
        }
    }

    private func moved(_ drag: Drag) {
        switch (motion, drag) {
        case (.leaving, _), (.fallen, _): return
        case (_, .aside(let moved)): motion = .following(moved)
        case (_, .down(let moved)): motion = .falling(moved)
        case (.resting, .letGo), (.resting, .lost): return
        case (_, .lost): goBack()
        case (.following(let moved), .letGo(let speed)):
            guard let side = SwipeSide.released(moved: moved, predicted: moved + speed.width, width: width) else {
                return goBack()
            }
            leave(.leaving(side)) { send(side) }
        case (.falling(let moved), .letGo(let speed)):
            guard let down, SwipeSide.leaves(moved: moved, predicted: moved + speed.height, width: width) else {
                return goBack()
            }
            leave(.fallen) { down.send() }
        }
    }

    private func goBack() {
        withAnimation(still ? nil : .spring(duration: 0.3)) { motion = .resting }
    }

    /// Takes the card off as `away` says, then tells Roc.
    private func leave(_ away: Motion, tell: @escaping @MainActor () -> Void) {
        withAnimation(.easeOut(duration: still ? 0 : 0.2)) {
            motion = away
        } completion: {
            // Roc's turn draws what stands here next, back in the card's place.
            tell()
            motion = .resting
        }
    }
}

/// A swiped card's way off the bottom.
struct Falls {
    /// What VoiceOver calls it.
    let name: String
    /// Tells Roc.
    let send: @MainActor () -> Void

    /// `down`'s, or none when a drag down is the scroll's.
    init?(_ down: SwipeDown, event: @escaping @MainActor (Route, [UInt8]) -> Void) {
        guard case .leaves(let name, let route) = down else { return nil }
        self.name = name
        send = { event(route, []) }
    }
}

/// What a finger, or a mouse held down, does to a card.
private enum Drag {
    /// It has moved this far sideways (right is above zero).
    case aside(CGFloat)
    /// It has moved this far down.
    case down(CGFloat)
    /// It is up, at a speed that would carry it this much further.
    case letGo(CGSize)
    /// The phone took it away (a call comes in).
    case lost
}

extension View {
    /// Tells `moved` of the drags that are the card's.
    @ViewBuilder
    fileprivate func cardPan(falls: Bool, moved: @escaping @MainActor (Drag) -> Void) -> some View {
        #if os(iOS)
            gesture(CardPan(falls: falls, moved: moved))
        #else
            modifier(CardDrag(falls: falls, moved: moved))
        #endif
    }
}

#if os(macOS)
    /// A mouse's drags of a card: sideways, and down if it `falls`. A Mac scrolls with no button held, so
    /// no scroll wants them.
    private struct CardDrag: ViewModifier {
        let falls: Bool
        let moved: @MainActor (Drag) -> Void
        /// Which way the drag set off, until it ends.
        @State private var way: Axis?

        func body(content: Content) -> some View {
            content.gesture(
                DragGesture()
                    .onChanged { drag in
                        let far = drag.translation
                        let sets = way ?? (falls && abs(far.height) > abs(far.width) ? .vertical : .horizontal)
                        way = sets
                        moved(sets == .horizontal ? .aside(far.width) : .down(far.height))
                    }
                    .onEnded { drag in
                        way = nil
                        moved(
                            .letGo(
                                CGSize(
                                    width: drag.predictedEndTranslation.width - drag.translation.width,
                                    height: drag.predictedEndTranslation.height - drag.translation.height)))
                    })
        }
    }
#endif

#if os(iOS)
    /// The drags that are the card's: sideways, and down if it `falls` and every scroll under the finger
    /// was at its top when the finger came down. It settles which as the drag starts, and the scrolls
    /// wait for it: one that is not the card's is theirs. (UIKit's, because a SwiftUI drag around a
    /// scroll view keeps that from scrolling.)
    private struct CardPan: UIGestureRecognizerRepresentable {
        /// Whether down is the card's.
        let falls: Bool
        /// Hears the drag.
        let moved: @MainActor (Drag) -> Void

        func makeCoordinator(converter: CoordinateSpaceConverter) -> Settles { Settles() }

        func makeUIGestureRecognizer(context: Context) -> UIPanGestureRecognizer {
            let pan = UIPanGestureRecognizer()
            pan.maximumNumberOfTouches = 1
            pan.delegate = context.coordinator
            context.coordinator.falls = falls
            return pan
        }

        func updateUIGestureRecognizer(_ pan: UIPanGestureRecognizer, context: Context) {
            context.coordinator.falls = falls
        }

        func handleUIGestureRecognizerAction(_ pan: UIPanGestureRecognizer, context: Context) {
            let far = pan.translation(in: nil)
            switch pan.state {
            case .began, .changed: moved(context.coordinator.sideways ? .aside(far.x) : .down(far.y))
            case .ended:
                // How far a finger's speed carries, in seconds of it, as SwiftUI's own drag predicts it.
                let speed = pan.velocity(in: nil)
                moved(.letGo(CGSize(width: speed.x / 4, height: speed.y / 4)))
            case .cancelled, .failed: moved(.lost)
            default: break
            }
        }

        /// Settles whose a drag is.
        @MainActor
        final class Settles: NSObject, UIGestureRecognizerDelegate {
            /// Whether down is the card's.
            var falls = false
            /// Whether the card's drag set off sideways, not down.
            private(set) var sideways = true
            private var fromTop = true

            func gestureRecognizer(_: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
                let around = sequence(first: touch.view, next: { $0?.superview }).compactMap { $0 as? UIScrollView }
                fromTop = around.allSatisfy { $0.contentOffset.y + $0.adjustedContentInset.top <= 1 }
                return true
            }

            func gestureRecognizerShouldBegin(_ recognizer: UIGestureRecognizer) -> Bool {
                guard let pan = recognizer as? UIPanGestureRecognizer else { return false }
                // Its speed: iOS asks before it counts how far the finger has come.
                let way = pan.velocity(in: nil)
                sideways = abs(way.x) > abs(way.y)
                return sideways || (falls && fromTop && way.y > 0)
            }

            func gestureRecognizer(
                _: UIGestureRecognizer, shouldBeRequiredToFailBy other: UIGestureRecognizer
            ) -> Bool {
                other.view is UIScrollView && other is UIPanGestureRecognizer
            }
        }
    }
#endif
