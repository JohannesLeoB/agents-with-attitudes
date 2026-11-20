import AppKit
import Design
import Shell
import SwiftUI

public struct HeaderTitle: View {
    @Environment(\.appearance) private var appearance
    let text: Text
    let detail: Text?
    let detailTone: KeyPath<Colors, ColorValue>
    let count: String?
    let help: Text?
    let menuTitle: Text?
    let menu: (() -> [MenuEntry])?
    @State private var hovering = false
    @State private var open = false
    @State private var anchor = AnchorBox()
    @State private var natural: Double?

    public init(text: Text, detail: Text? = nil, detailTone: KeyPath<Colors, ColorValue> = \.inkTertiary, count: String? = nil, help: Text? = nil,
                menuTitle: Text? = nil, menu: (() -> [MenuEntry])? = nil) {
        self.text = text
        self.detail = detail
        self.detailTone = detailTone
        self.count = count
        self.help = help
        self.menuTitle = menuTitle
        self.menu = menu
    }

    public var body: some View {
        HStack(spacing: Raster.gap) {
            if menu != nil {
                Button(action: show) { label }
                    .buttonStyle(.plain)
                    .overlay {
                        RightClickOverlay { _ in show() }
                    }
                    .onHover { hovering = $0 }
                    .accessibilityAction(named: menuTitle ?? text) { show() }
            } else {
                label
            }
            if let count { Counter(value: count) }
        }
        .help(help ?? text)
        .layoutPriority(1)
        .background(alignment: .leading) { probe }
        .preference(key: HeadTitleWidth.self, value: natural)
        .animation(appearance.ease(Tokens.Duration.hover), value: hovering || open)
    }

    private var probe: some View {
        HStack(spacing: Raster.gap) {
            VStack(alignment: .leading, spacing: 0) {
                text.designText(\.ink, size: Tokens.TextSize.body, weight: .medium).lineLimit(1)
                if let detail { detail.designText(detailTone, size: Tokens.TextSize.small).lineLimit(1) }
            }
            if let count { Counter(value: count) }
        }
        .fixedSize()
        .hidden()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onGeometryChange(for: Double.self) { Double($0.size.width) } action: { natural = $0 }
    }

    private var label: some View {
        let lit = menu != nil && (hovering || open)
        return VStack(alignment: .leading, spacing: 0) {
            text
                .designText(\.ink, size: Tokens.TextSize.body, weight: .medium)
                .lineLimit(1)
                .truncationMode(.middle)
            if let detail {
                detail
                    .designText(detailTone, size: Tokens.TextSize.small)
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
        }
            .padding(.horizontal, Raster.rowInset)
            .frame(minHeight: Raster.mark)
            .background(Capsule().fill(lit ? appearance.color(\.hover) : Color.clear))
            .contentShape(Capsule())
            .padding(.horizontal, -Raster.rowInset)
            .background(AnchorMarker(box: anchor))
    }

    private func show() {
        guard let menu else { return }
        open = true
        anchor.showMenu(menu()) { open = false }
    }
}
