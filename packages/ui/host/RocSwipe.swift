// The card a person swipes away to one side (`ui-swipe`).
import SwiftUI

/// Content that follows a sideways drag. SwiftUI alone moves it: Roc hears nothing until it is let
/// go, and then only a swipe (`SwipeSide.released`), once the card is off the screen; anything less
/// springs back. A drag that starts up or down is the scroll's around it. VoiceOver reads the
/// content as one element with an action for each side.
struct RocSwipe<Content: View>: View {
    /// The side's names, for VoiceOver.
    let props: SwipeProps
    /// Where a swipe goes.
    let send: @MainActor (SwipeSide) -> Void
    /// The card.
    @ViewBuilder let content: Content

    /// What the card is doing.
    private enum Motion: Equatable {
        /// In its place, or springing back to it.
        case resting
        /// Under a finger moving sideways.
        case following
        /// Under a finger that set off up or down: not ours.
        case scrolling
        /// Swiped, on its way off; it hears no other drag.
        case leaving
    }

    @State private var motion = Motion.resting
    @State private var offset: CGFloat = 0
    @State private var width: CGFloat = 0
    /// Whether a finger is down. SwiftUI puts it back when it takes a drag away without ending it
    /// (a call comes in), which `onEnded` never says.
    @GestureState private var held = false
    @Environment(\.accessibilityReduceMotion) private var still

    /// The card, where the drag has it.
    var body: some View {
        content
            .contentShape(Rectangle())
            .offset(x: offset)
            .onGeometryChange(for: CGFloat.self) {
                $0.size.width
            } action: {
                width = $0
            }
            // Beside the scroll's own drag, not instead of it.
            .simultaneousGesture(drag)
            .onChange(of: held) { if !held { letGo(nil) } }
            .accessibilityElement(children: .combine)
            .accessibilityAction(named: props.left) { send(.left) }
            .accessibilityAction(named: props.right) { send(.right) }
    }

    private var drag: some Gesture {
        DragGesture(minimumDistance: 12)
            .updating($held) { _, held, _ in held = true }
            .onChanged { now in
                if motion == .resting {
                    motion = abs(now.translation.width) > abs(now.translation.height) ? .following : .scrolling
                }
                if motion == .following { offset = now.translation.width }
            }
            .onEnded { end in
                letGo(
                    .released(
                        moved: end.translation.width, predicted: end.predictedEndTranslation.width, width: width))
            }
    }

    /// The finger is up: the card leaves to `side`, or goes back when there is none.
    private func letGo(_ side: SwipeSide?) {
        switch motion {
        case .resting, .leaving: return
        case .scrolling: motion = .resting
        case .following:
            guard let side else {
                motion = .resting
                withAnimation(still ? nil : .spring(duration: 0.3)) { offset = 0 }
                return
            }
            motion = .leaving
            withAnimation(.easeOut(duration: still ? 0 : 0.2)) {
                offset = side == .right ? width * 1.5 : -width * 1.5
            } completion: {
                // Roc's turn draws what stands here next, back in the card's place.
                send(side)
                offset = 0
                motion = .resting
            }
        }
    }
}
