import AppKit
import Core
import Design
import Shell
import SwiftUI

public struct LaneRow<Trailing: View>: View {
    @Environment(\.appearance) private var appearance
    let path: IconPath?
    let letters: String?
    let ink: Color?
    let label: Text
    let selected: Bool
    let count: String?
    let countTone: KeyPath<Colors, ColorValue>
    let level: Int
    let menu: (() -> [MenuEntry])?
    let action: () -> Void
    let trailing: Trailing
    @State private var hovering = false
    @State private var menuOpen = false

    public init(path: IconPath?, letters: String? = nil, ink: Color? = nil, label: Text, selected: Bool, count: String? = nil,
                countTone: KeyPath<Colors, ColorValue> = \.inkTertiary, level: Int = 0, menu: (() -> [MenuEntry])? = nil,
                action: @escaping () -> Void, @ViewBuilder trailing: () -> Trailing) {
        self.path = path
        self.letters = letters
        self.ink = ink
        self.label = label
        self.selected = selected
        self.count = count
        self.countTone = countTone
        self.level = level
        self.menu = menu
        self.action = action
        self.trailing = trailing()
    }

    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: CGFloat(Tokens.Radius.row))
        HStack(spacing: Raster.markGap) {
            if let path {
                Mark(inverted: selected, tone: selected ? \.onInverse : \.inkTertiary, ink: selected ? nil : ink) { Glyph(path: path) }
            } else if let letters {
                Mark(.text(letters), inverted: selected, tone: selected ? \.onInverse : \.inkTertiary, ink: selected ? nil : ink)
            }
            label
                .designText(selected ? \.onInverse : \.ink, (selected ? Tokens.TextStyle.bodyEmphasis : Tokens.TextStyle.body))
                .lineLimit(1)
                .truncationMode(.middle)
                .help(label)
                .frame(maxWidth: .infinity, alignment: .leading)
            HStack(spacing: Raster.gap) {
                if let count {
                    Counter(value: count, tone: countTone)
                }
                trailing
            }
        }
        .padding(.leading, Raster.rowInset + Raster.indent(level))
        .padding(.trailing, Raster.rowInset)
        .frame(height: Raster.row)
        .background(shape.fill(selected ? appearance.color(\.inverse) : Color.clear))
        .ring(shape, (hovering || menuOpen) && !selected ? appearance.color(\.lineStrong) : nil)
        .contentShape(shape)
        .onTapGesture(perform: action)
        .overlay {
            if let menu {
                RightClickOverlay { point in
                    menuOpen = true
                    MenuPanel.shared.show(entries: menu(), anchor: .point(point), window: NSApp.keyWindow, appearance: appearance) { menuOpen = false }
                }
            }
        }
        .environment(\.rowSelected, selected)
        .onHover { hovering = $0 }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(label)
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
        .accessibilityAction { action() }
    }
}

extension LaneRow where Trailing == EmptyView {
    public init(glyph: Icon, ink: Color? = nil, label: Text, selected: Bool, count: String? = nil,
                countTone: KeyPath<Colors, ColorValue> = \.inkTertiary, menu: (() -> [MenuEntry])? = nil, action: @escaping () -> Void) {
        self.init(path: glyph.path, ink: ink, label: label, selected: selected, count: count, countTone: countTone, menu: menu,
                  action: action) { EmptyView() }
    }

    public init(letters: String, label: Text, selected: Bool, count: String? = nil, countTone: KeyPath<Colors, ColorValue> = \.inkTertiary,
                menu: (() -> [MenuEntry])? = nil, action: @escaping () -> Void) {
        self.init(path: nil, letters: letters, label: label, selected: selected, count: count, countTone: countTone, menu: menu,
                  action: action) { EmptyView() }
    }

    public init(path: IconPath?, label: Text, selected: Bool, count: String? = nil, countTone: KeyPath<Colors, ColorValue> = \.inkTertiary,
                level: Int = 0, menu: (() -> [MenuEntry])? = nil, action: @escaping () -> Void) {
        self.init(path: path, label: label, selected: selected, count: count, countTone: countTone, level: level, menu: menu,
                  action: action) { EmptyView() }
    }
}
