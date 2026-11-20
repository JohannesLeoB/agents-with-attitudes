import AppKit
import Design
import Shell
import SwiftUI

public struct DeckHead<Trailing: View>: View {
    @Environment(\.appearance) private var appearance
    @Environment(\.isEnabled) private var isEnabled
    let glyph: Icon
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

    public init(glyph: Icon, label: Text, meta: String?, named: Bool, shortcut: KeyboardShortcut? = nil, menu: [MenuEntry] = [],
                menuTitle: String = "", action: @escaping () -> Void, @ViewBuilder trailing: () -> Trailing) {
        self.glyph = glyph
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
        let ink = appearance.color(\.ink)
        HStack(spacing: CGFloat(Tokens.Spacing.step8)) {
            Button(action: action) {
                DeckLine(trailing: 0) {
                    Mark(.icon(glyph), ink: ink)
                        .background(Circle().fill(hovering && isEnabled ? appearance.color(\.hover) : Color.clear))
                        .ring(Circle(), hovering && isEnabled ? appearance.color(\.inkTertiary) : nil)
                } label: {
                    label
                        .typeStyle(Tokens.TextStyle.bodyEmphasis)
                        .lineLimit(1)
                }
                .foregroundStyle(ink)
                .opacity(isEnabled ? 1 : Tokens.Opacity.disabled)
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
                    MenuPanel.shared.show(entries: menu, anchor: .point(point), window: NSApp.keyWindow, appearance: appearance)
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
    public init(glyph: Icon, label: Text, meta: String?, named: Bool, shortcut: KeyboardShortcut? = nil, menu: [MenuEntry] = [],
                menuTitle: String = "", action: @escaping () -> Void) {
        self.init(glyph: glyph, label: label, meta: meta, named: named, shortcut: shortcut, menu: menu, menuTitle: menuTitle,
                  action: action) { EmptyView() }
    }
}
