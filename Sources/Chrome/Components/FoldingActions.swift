import Design
import Shell
import SwiftUI

public struct FoldingAction: Identifiable {
    public let id: String
    let label: Text
    let kind: TextButtonKind
    let disabled: Bool
    let action: () -> Void

    public init(id: String, label: Text, kind: TextButtonKind = .neutral, disabled: Bool = false, action: @escaping () -> Void) {
        self.id = id
        self.label = label
        self.kind = kind
        self.disabled = disabled
        self.action = action
    }
}

public struct FoldingActions: View {
    let actions: [FoldingAction]
    let moreHelp: String

    public init(actions: [FoldingAction], moreHelp: String) {
        self.actions = actions
        self.moreHelp = moreHelp
    }

    public var body: some View {
        ViewThatFits(in: .horizontal) {
            ForEach(Array((0...actions.count).reversed()), id: \.self) { shown in
                strip(shown)
            }
        }
    }

    private func strip(_ shown: Int) -> some View {
        HStack(spacing: Raster.gap) {
            ForEach(actions.prefix(shown)) { item in
                TextButton(label: item.label, kind: item.kind, disabled: item.disabled, action: item.action)
            }
            if shown < actions.count {
                FoldedActions(actions: Array(actions.dropFirst(shown)), help: moreHelp)
            }
        }
    }
}

private struct FoldedActions: View {
    let actions: [FoldingAction]
    let help: String
    @State private var anchor = AnchorBox()

    var body: some View {
        SymbolButton(help: help, glyph: .more, tone: \.inkSecondary) {
            anchor.showMenu(actions.filter { !$0.disabled }.map { item in
                .row(MenuItem(id: item.id, label: item.label, action: item.action))
            })
        }
        .background(AnchorMarker(box: anchor))
    }
}
