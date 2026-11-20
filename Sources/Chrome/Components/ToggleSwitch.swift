import Design
import SwiftUI

public struct ToggleSwitch: View {
    @Environment(\.appearance) private var appearance
    @Binding var isOn: Bool
    let labelKey: String

    public init(isOn: Binding<Bool>, labelKey: String) {
        self._isOn = isOn
        self.labelKey = labelKey
    }

    public var body: some View {
        let height = Tokens.Size.controlHeightSmall
        let knob = Tokens.Spacing.step16
        Button(action: { isOn.toggle() }) {
            ZStack(alignment: .topLeading) {
                Capsule().fill(isOn ? appearance.color(\.ink) : Color.clear)
                Circle()
                    .fill(appearance.color(isOn ? \.lane : \.inkTertiary))
                    .frame(width: CGFloat(knob), height: CGFloat(knob))
                    .offset(
                        x: CGFloat(isOn ? Tokens.Size.toggleKnobOffsetOn : Tokens.Size.toggleKnobOffsetOff),
                        y: CGFloat(Tokens.Spacing.step2)
                    )
            }
            .frame(width: CGFloat(Tokens.Size.switchWidth), height: CGFloat(height))
            .ring(Capsule(), isOn ? nil : appearance.color(\.lineStrong))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(appearance.text(labelKey))
        .accessibilityAddTraits(isOn ? .isSelected : [])
        .animation(appearance.ease(Tokens.Duration.toggle), value: isOn)
    }
}
