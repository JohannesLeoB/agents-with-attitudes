import Design
import SwiftUI

/// A hover pill around any label; the label stands on the column edge and the pill hangs out beyond it.
public struct PillButton<Label: View>: View {
    @Environment(\.appearance) private var appearance
    let press: Double
    let action: () -> Void
    let label: Label
    @State private var hovering = false

    public init(press: Double = 1, action: @escaping () -> Void, @ViewBuilder label: () -> Label) {
        self.press = press
        self.action = action
        self.label = label()
    }

    public var body: some View {
        Group {
            if press == 1 {
                button.buttonStyle(.plain)
            } else {
                button.buttonStyle(PressScaleButtonStyle(scale: press))
            }
        }
        .padding(.leading, -CGFloat(Tokens.Spacing.step8))
        .onHover { hovering = $0 }
        .animation(appearance.ease(Tokens.Duration.hover), value: hovering)
    }

    private var button: some View {
        Button(action: action) {
            label
                .padding(.horizontal, CGFloat(Tokens.Spacing.step8))
                .frame(height: CGFloat(Tokens.Size.controlHeight))
                .background(Capsule().fill(hovering ? appearance.color(\.hover) : Color.clear))
                .contentShape(Capsule())
        }
    }
}
