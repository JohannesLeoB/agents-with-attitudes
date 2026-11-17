import Design
import Shell
import SwiftUI

public struct SelectionBarAction: Identifiable {
    public let id: String
    public let label: Text
    public let disabled: Bool
    public let perform: (AnchorBox) -> Void

    public init(id: String, label: Text, disabled: Bool = false, perform: @escaping (AnchorBox) -> Void) {
        self.id = id
        self.label = label
        self.disabled = disabled
        self.perform = perform
    }
}

public struct SelectionBar: View {
    @Environment(\.appearance) private var appearance
    let count: Text
    let actions: [SelectionBarAction]
    let clear: Text
    let onClear: () -> Void

    public init(count: Text, actions: [SelectionBarAction], clear: Text, onClear: @escaping () -> Void) {
        self.count = count
        self.actions = actions
        self.clear = clear
        self.onClear = onClear
    }

    public var body: some View {
        HStack(spacing: CGFloat(Tokens.Spacing.step8)) {
            count
                .font(.face(Tokens.TextSize.small))
                .foregroundStyle(appearance.color(\.onInverse))
                .lineLimit(1)
                .truncationMode(.tail)
                .help(count)
                .frame(maxWidth: .infinity, alignment: .leading)
                .layoutPriority(-1)
            ForEach(actions) { action in
                SelectionBarEntry(action: action)
            }
            TextButton(label: clear, kind: .inverse, size: .compact, action: onClear)
                .keyboardShortcut(.cancelAction)
        }
        .padding(.leading, CGFloat(Tokens.Spacing.step16))
        .padding(.trailing, CGFloat(Tokens.Spacing.step8))
        .frame(height: CGFloat(Tokens.Size.selectionBarHeight))
        .background(Capsule().fill(appearance.color(\.inverse)))
        .shadowLayers(Capsule())
        .accessibilityElement(children: .contain)
    }
}

private struct SelectionBarEntry: View {
    let action: SelectionBarAction
    @State private var anchor = AnchorBox()

    var body: some View {
        TextButton(label: action.label, kind: .inverse, size: .compact, disabled: action.disabled) { action.perform(anchor) }
            .background(AnchorMarker(box: anchor))
    }
}
