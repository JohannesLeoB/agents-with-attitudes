import AppKit
import Design
import Shell
import SwiftUI

public struct ChoiceButton: View {
    @Environment(\.appearance) private var appearance
    let label: Text
    let truncation: Text.TruncationMode
    let entries: () -> [MenuEntry]
    let anchor: AnchorBox?
    @State private var own = AnchorBox()

    public init(label: Text, truncation: Text.TruncationMode = .tail, entries: @escaping () -> [MenuEntry], anchor: AnchorBox? = nil) {
        self.label = label
        self.truncation = truncation
        self.entries = entries
        self.anchor = anchor
    }

    public var body: some View {
        Button(action: open) {
            HStack(spacing: CGFloat(Tokens.Spacing.step8)) {
                label.lineLimit(1).truncationMode(truncation)
                Glyph(.chevron, size: Tokens.Size.iconSmall, stroke: Tokens.Size.iconSmallStroke)
            }
            .font(.face(Tokens.TextSize.body))
            .foregroundStyle(appearance.color(\.ink))
            .padding(.leading, CGFloat(Tokens.Spacing.step12))
            .padding(.trailing, CGFloat(Tokens.Spacing.step8))
            .frame(height: CGFloat(Tokens.Size.controlHeight))
            .ring(Capsule(), appearance.color(\.lineStrong))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .help(label)
        .background(AnchorMarker(box: anchor ?? own))
    }

    private func open() {
        (anchor ?? own).showMenu(entries())
    }
}
