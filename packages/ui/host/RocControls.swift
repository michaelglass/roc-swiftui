import SwiftUI

// The host's controls: what Roc's elements are drawn with that SwiftUI has no element for. The
// colours they wear are Roc's (the app's theme); none is named here.

/// The main buttons: pills as wide as they may be, in their fill and text colours, 56 pt with
/// headline text, rounded and heavy. A disabled pill is dimmed, as the system dims its buttons,
/// so a pill that does nothing does not look tappable.
struct PillButtonStyle: ButtonStyle {
    /// The pill's colour.
    let fill: Color
    /// The title's colour.
    let text: Color

    /// The pill, dimmed while pressed or disabled.
    func makeBody(configuration: Configuration) -> some View {
        Pill(label: configuration.label, pressed: configuration.isPressed, fill: fill, text: text)
    }

    /// The pill itself: a view, since a style cannot read whether its button is enabled.
    private struct Pill: View {
        /// The button's title.
        let label: Configuration.Label
        /// Whether the button is pressed.
        let pressed: Bool
        /// The pill's colour.
        let fill: Color
        /// The title's colour.
        let text: Color
        @Environment(\.isEnabled) private var isEnabled

        /// The title on its pill.
        var body: some View {
            label
                .font(.system(.headline, design: .rounded, weight: .heavy))
                .frame(maxWidth: .infinity, minHeight: 56)
                .foregroundStyle(text)
                .background(fill, in: Capsule())
                .opacity(isEnabled ? (pressed ? 0.8 : 1) : 0.4)
        }
    }
}

/// A chosen capsule choice's colours, and the others'.
struct CapsuleColors {
    /// The chosen choice's fill.
    let chosenFill: Color
    /// The chosen choice's title colour.
    let chosenInk: Color
    /// The other choices' fill.
    let fill: Color
    /// The other choices' title colour.
    let ink: Color
}

/// A row of capsule choices, one chosen: subheadline rounded
/// heavy titles, at least 44 pt high, 8 pt apart, sharing the width equally. VoiceOver reads each
/// choice's `label` and hears the chosen one as selected.
struct CapsuleChoices<Value: Equatable & Sendable>: View {
    /// One choice: what choosing it sends, its title, and what VoiceOver reads.
    struct Choice: Equatable, Sendable {
        /// What choosing it sends.
        let value: Value
        /// Its title.
        let title: String
        /// What VoiceOver reads for it.
        let label: String
    }

    /// The choices, one of them chosen.
    let choices: Chosen<Choice>
    /// The capsules' colours.
    let colors: CapsuleColors
    /// Called with a choice's value when it is tapped.
    let choose: (Value) -> Void

    /// The capsules in a row.
    var body: some View {
        HStack(spacing: 8) {
            ForEach(choices.all.indices, id: \.self) { index in
                capsule(choices.all[index], chosen: index == choices.before.count)
            }
        }
    }

    private func capsule(_ choice: Choice, chosen: Bool) -> some View {
        Button {
            choose(choice.value)
        } label: {
            Text(choice.title)
                .font(.system(.subheadline, design: .rounded, weight: .heavy))
                .frame(maxWidth: .infinity, minHeight: 44)
                .foregroundStyle(chosen ? colors.chosenInk : colors.ink)
                .background(chosen ? colors.chosenFill : colors.fill, in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(choice.label)
        .accessibilityAddTraits(chosen ? .isSelected : [])
    }
}
