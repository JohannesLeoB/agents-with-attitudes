import AppKit
import Design
import Shell
import SwiftUI

public struct DeckHead<Trailing: View>: View {
    @Environment(\.appearance) private var appearance
    let label: Text
    let meta: String?
    let named: Bool
    let shortcut: KeyboardShortcut?
    let menu: [MenuEntry]
    let menuTitle: String
    let action: () -> Void
    let trailing: Trailing
    @State private var hovering = false
    @State private var anchor = AnchorBox()

    public init(label: Text, meta: String?, named: Bool, shortcut: KeyboardShortcut? = nil, menu: [MenuEntry] = [], menuTitle: String = "",
                action: @escaping () -> Void, @ViewBuilder trailing: () -> Trailing) {
        self.label = label
        self.meta = meta
        self.named = named
        self.shortcut = shortcut
        self.menu = menu
        self.menuTitle = menuTitle
        self.action = action
        self.trailing = trailing()
    }

    public var body: some View {
        let side = CGFloat(Tokens.Size.symbolSize)
        let ink = appearance.color(\.ink)
        HStack(spacing: CGFloat(Tokens.Spacing.step8)) {
            Button(action: action) {
                DeckLine(trailing: 0) {
                    Glyph(.compose)
                        .frame(width: side, height: side)
                        .background(Circle().fill(hovering ? appearance.color(\.hover) : Color.clear))
                        .ring(Circle(), hovering ? appearance.color(\.inkTertiary) : ink.opacity(Tokens.Opacity.ringOnMark))
                } label: {
                    label
                        .typeStyle(Tokens.TextStyle.bodyEmphasis)
                        .lineLimit(1)
                }
                .foregroundStyle(ink)
                .contentShape(Rectangle())
            }
            .buttonStyle(PressScaleButtonStyle(scale: Tokens.Scale.pressTile))
            .keyboardShortcut(shortcut)
            .help(label)
            .onHover { hovering = $0 }
            .layoutPriority(1)
            HStack(spacing: CGFloat(Tokens.Spacing.step8)) {
                if let meta {
                    Text(verbatim: meta)
                        .typeStyle(Tokens.TextStyle.caption)
                        .foregroundStyle(ink)
                        .lineLimit(1)
                        .truncationMode(.tail)
                        .opacity(Tokens.Opacity.cardMeta)
                }
                Spacer(minLength: 0)
                trailing
            }
            .opacity(named ? 1 : 0)
            .padding(.trailing, Deck.toggleRoom)
            .allowsHitTesting(false)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(height: Deck.row)
        .overlay {
            if !menu.isEmpty {
                RightClickOverlay { point in
                    MenuPanel.shared.show(entries: menu, anchor: .point(point), window: NSApp.keyWindow)
                }
            }
        }
        .background(AnchorMarker(box: anchor))
        .accessibilityActions {
            if !menu.isEmpty {
                Button(menuTitle) { anchor.showMenu(menu) }
            }
        }
        .animation(appearance.ease(Tokens.Duration.hover), value: hovering)
    }
}

extension DeckHead where Trailing == EmptyView {
    public init(label: Text, meta: String?, named: Bool, shortcut: KeyboardShortcut? = nil, menu: [MenuEntry] = [], menuTitle: String = "",
                action: @escaping () -> Void) {
        self.init(label: label, meta: meta, named: named, shortcut: shortcut, menu: menu, menuTitle: menuTitle, action: action) { EmptyView() }
    }
}
