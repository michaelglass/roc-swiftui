// When a sideways drag is a swipe: arithmetic only, so a test on the Mac reads it.
import CoreGraphics

/// A side a card is swiped to: the screen's own left and right, whatever the language.
enum SwipeSide: Equatable, Sendable {
    /// Off to the left.
    case left
    /// Off to the right.
    case right

    /// The side a card let go goes to, or none when it springs back. `moved` is how far the finger
    /// took it (right is above zero), `predicted` where it would come to rest at the speed it was
    /// let go, `width` the card's own. A swipe is a third of the width moved, or a flick that would
    /// carry it past half; but not one flicked back the other way.
    static func released(moved: CGFloat, predicted: CGFloat, width: CGFloat) -> SwipeSide? {
        guard moved != 0 else { return nil }
        let side = moved > 0 ? SwipeSide.right : .left
        return leaves(moved: abs(moved), predicted: moved > 0 ? predicted : -predicted, width: width) ? side : nil
    }

    /// Whether a card let go leaves the way the finger took it, `moved` far and at a speed that
    /// would bring it to `predicted`, both counted that way: to a side, or down. Down is measured
    /// against the card's width too, so a tall card goes as easily as a low one.
    static func leaves(moved: CGFloat, predicted: CGFloat, width: CGFloat) -> Bool {
        width > 0 && moved > 0 && predicted > 0 && (moved >= width / 3 || predicted >= width / 2)
    }
}
