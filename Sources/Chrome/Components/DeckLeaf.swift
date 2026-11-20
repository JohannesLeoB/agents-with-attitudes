import AppKit
import Design
import Shell
import SwiftUI

public struct DeckLeaf: View {
    @Environment(\.appearance) private var appearance
    let entry: DeckEntry
    let level: Int
    let last: Bool
    let named: Bool
    let menu: (() -> [MenuEntry])?
    let action: () -> Void
    @State private var hovering = false
    @State private var anchor = AnchorBox()

    public init(entry: DeckEntry, level: Int, last: Bool, named: Bool, menu: (() -> [MenuEntry])?, action: @escaping () -> Void) {
        self.entry = entry
        self.level = level
        self.last = last
        self.named = named
        self.menu = menu
        self.action = action
    }

    private var step: StackStep { appearance.stackStep(level) }

    public var body: some View {
        let ink = appearance.paint(step.ink)
        let shape = Deck.bottomRounded(Tokens.Radius.card)
        Button(action: action) {
            DeckMark(mark: entry.mark, name: entry.name, ink: ink, alert: entry.alert, named: named)
                .opacity(entry.faint ? Tokens.Opacity.disabled : 1)
                .foregroundStyle(ink)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                .background(appearance.paint(step.surface).animation(appearance.ease(Tokens.Duration.stackBackground, Tokens.Easing.stack), value: level))
                .lacquer(shape, step: step, drop: !last)
                .contentShape(shape)
        }
        .buttonStyle(.plain)
        .overlay {
            if let menu {
                RightClickOverlay { point in
                    MenuPanel.shared.show(entries: menu(), anchor: .point(point), window: NSApp.keyWindow, appearance: appearance)
                }
            }
        }
        .background(AnchorMarker(box: anchor))
        .offset(y: !last && hovering ? CGFloat(Tokens.Spacing.step4) : 0)
        .onHover { hovering = $0 }
        .help(Text(verbatim: entry.help))
        .accessibilityLabel(Text(verbatim: entry.help))
        .accessibilityValue(Text(verbatim: entry.alert ? entry.alertHint : ""))
        .accessibilityAction(named: Text(verbatim: entry.menuTitle)) {
            if let menu { anchor.showMenu(menu()) }
        }
        .animation(appearance.ease(Tokens.Duration.deckLift, Tokens.Easing.stackGlyphSpring), value: hovering)
    }
}
