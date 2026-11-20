import Design
import SwiftUI

public struct Swatches: View {
    @Environment(\.appearance) private var appearance
    let colors: [Color]
    let names: [Text]
    let selected: Int?
    let choose: (Int) -> Void

    public init(colors: [Color], names: [Text], selected: Int?, choose: @escaping (Int) -> Void) {
        self.colors = colors
        self.names = names
        self.selected = selected
        self.choose = choose
    }

    public var body: some View {
        HStack(spacing: CGFloat(Tokens.Spacing.step8)) {
            ForEach(colors.indices, id: \.self) { index in
                let on = index == selected
                let ring = CGFloat(Tokens.Size.selectionRingWidth)
                Button(action: { choose(index) }) {
                    Circle()
                        .fill(colors[index])
                        .frame(width: CGFloat(Tokens.Size.controlHeightSmall), height: CGFloat(Tokens.Size.controlHeightSmall))
                        .ring(Circle(), appearance.color(\.lineStrong))
                        .padding(on ? ring : 0)
                        .ring(Circle(), on ? appearance.color(\.ink) : nil)
                        .padding(on ? 0 : ring)
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(names.indices.contains(index) ? names[index] : Text(verbatim: ""))
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
    }
}
