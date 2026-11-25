import AppKit
import Carbon.HIToolbox
import Design
import SwiftUI

public struct AnchoredMenu: View {
    @Environment(\.appearance) private var appearance
    let width: Double?
    let entries: [MenuEntry]
    /// Taller menus than this scroll; nil lets the menu take its natural height.
    let maxHeight: Double?
    let dismiss: () -> Void

    public init(width: Double? = nil, entries: [MenuEntry], maxHeight: Double? = nil, dismiss: @escaping () -> Void = {}) {
        self.width = width
        self.entries = entries
        self.maxHeight = maxHeight
        self.dismiss = dismiss
    }

    private var rows: some View {
        VStack(spacing: 0) {
            ForEach(entries) { entry in
                switch entry {
                case .row(let row): MenuRow(row: row)
                case .head(_, let label): head(label)
                case .separator: separator
                }
            }
        }
        .padding(CGFloat(Tokens.Spacing.step4))
    }

    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: CGFloat(Tokens.Radius.contextMenu))
        Group {
            if let maxHeight {
                ScrollView { rows }
                    .scrollIndicators(.automatic)
                    .frame(height: CGFloat(maxHeight))
            } else {
                rows
            }
        }
        .frame(width: width.map { CGFloat($0) })
        .fixedSize(horizontal: width == nil, vertical: false)
        .background(shape.fill(appearance.color(\.menu)))
        .shadowLayers(shape)
        .eventMonitor([.leftMouseDown, .rightMouseDown, .keyDown]) { sample in
            if sample.event.type == .keyDown {
                guard sample.event.keyCode == UInt16(kVK_Escape) else { return false }
                dismiss()
                return true
            }
            if sample.local == nil { dismiss() }
            return false
        }
    }

    private func head(_ label: Text) -> some View {
        label
            .lineLimit(1)
            .typeStyle(Tokens.TextStyle.caption)
            .foregroundStyle(appearance.color(\.inkTertiary))
            .padding(.horizontal, CGFloat(Tokens.Size.menuSeparatorInset))
            .padding(.bottom, CGFloat(Tokens.Spacing.step4))
            .frame(maxWidth: .infinity, minHeight: CGFloat(Tokens.Size.chipHeight), alignment: .bottomLeading)
    }

    private var separator: some View {
        Hairline()
            .padding(.vertical, CGFloat(Tokens.Spacing.step4))
            .padding(.horizontal, CGFloat(Tokens.Size.menuSeparatorInset))
    }
}
