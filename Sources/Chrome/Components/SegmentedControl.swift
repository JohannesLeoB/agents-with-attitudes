import Design
import SwiftUI

public struct SegmentOption<ID: Hashable>: Identifiable {
    public let id: ID
    public let label: Text

    public init(id: ID, label: Text) {
        self.id = id
        self.label = label
    }
}

public struct SegmentedControl<ID: Hashable>: View {
    @Environment(\.appearance) private var appearance
    let options: [SegmentOption<ID>]
    @Binding var selection: ID
    @Namespace private var pill

    public init(options: [SegmentOption<ID>], selection: Binding<ID>) {
        self.options = options
        self._selection = selection
    }

    public var body: some View {
        HStack(spacing: 0) {
            ForEach(options) { option in
                let on = option.id == selection
                Button(action: { selection = option.id }) {
                    option.label
                        .lineLimit(1)
                        .typeStyle(Tokens.TextStyle.control)
                        .foregroundStyle(appearance.color(on ? \.onInverse : \.inkSecondary))
                        .padding(.horizontal, CGFloat(Tokens.Spacing.step8))
                        .frame(height: CGFloat(Tokens.Size.chipHeight))
                        .background {
                            if on {
                                Capsule()
                                    .fill(appearance.color(\.inverse))
                                    .matchedGeometryEffect(id: "segment", in: pill)
                            }
                        }
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .padding(CGFloat(Tokens.Spacing.step2))
        .ring(Capsule(), appearance.color(\.lineStrong))
        .animation(appearance.ease(Tokens.Duration.bloom, Tokens.Easing.bloom), value: selection)
    }
}
