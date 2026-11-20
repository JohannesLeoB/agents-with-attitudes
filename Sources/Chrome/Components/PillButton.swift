import Design
import SwiftUI

public struct PillButton<Label: View>: View {
    @Environment(\.appearance) private var appearance
    let action: () -> Void
    let label: Label
    @State private var hovering = false

    public init(action: @escaping () -> Void, @ViewBuilder label: () -> Label) {
        self.action = action
        self.label = label()
    }

    public var body: some View {
        Button(action: action) {
            label
                .padding(.horizontal, CGFloat(Tokens.Spacing.step8))
                .frame(height: CGFloat(Tokens.Size.controlHeight))
                .background(Capsule().fill(hovering ? appearance.color(\.hover) : Color.clear))
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .animation(appearance.ease(Tokens.Duration.hover), value: hovering)
    }
}
