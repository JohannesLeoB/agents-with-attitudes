import Shell
import Core
import Chrome
import Design
import SwiftUI

struct ItemStacksView: View {
    @Environment(\.appearance) private var appearance
    let items: [Item]
    @Environment(AppState.self) private var app
    @State private var expanded: Set<String> = []

    private var groups: [(title: String, items: [Item])] {
        let byPosition = Dictionary(items.map { ($0.position, $0) }, uniquingKeysWith: { first, _ in first })
        return GroupEngine.groups(items, by: app.groupBy).map { group in
            (group.title, group.positions.compactMap { byPosition[$0] })
        }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: Raster.listInset) {
                ForEach(groups, id: \.title) { group in
                    stack(group.title, group.items)
                }
            }
            .padding(.horizontal, Raster.listInset)
            .padding(.vertical, Raster.contentTop)
        }
        .scrollEdge()
    }

    private func stack(_ title: String, _ list: [Item]) -> some View {
        let isOpen = expanded.contains(title)
        let backCount = isOpen ? 0 : min(list.count - 1, 2)
        return VStack(spacing: 0) {
            ZStack(alignment: .top) {
                ForEach((0..<backCount).reversed(), id: \.self) { index in
                    RoundedRectangle(cornerRadius: Tokens.Radius.row, style: .continuous)
                        .fill(appearance.color(\.well))
                        .overlay(RoundedRectangle(cornerRadius: Tokens.Radius.row, style: .continuous)
                            .strokeBorder(appearance.color(\.line), lineWidth: Tokens.Size.hairline))
                        .frame(height: Tokens.Size.headerHeight)
                        .padding(.horizontal, CGFloat(index + 1) * Tokens.Size.stackDropOffset)
                        .offset(y: CGFloat(index + 1) * Tokens.Size.stackDropOffset)
                        .opacity(1 - Double(index) * 0.25)
                }
                header(title, symbol: symbol(for: title, list), count: list.count, isOpen: isOpen)
            }
            .padding(.bottom, CGFloat(backCount) * Tokens.Size.stackDropOffset)

            if isOpen {
                VStack(spacing: 0) {
                    ForEach(list) { item in StackRow(item: item, selected: app.selectedPosition == item.position) }
                }
                .padding(.top, Raster.listInset)
                .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: Tokens.Duration.stackLift), value: isOpen)
    }

    private func symbol(for title: String, _ list: [Item]) -> String {
        guard app.groupBy == .category, let first = list.first else { return "square.stack" }
        return MainCategory.symbol(for: first.mainCategory)
    }

    private func header(_ title: String, symbol: String, count: Int, isOpen: Bool) -> some View {
        Button {
            if isOpen { expanded.remove(title) } else { expanded.insert(title) }
        } label: {
            HStack(spacing: Raster.markGap) {
                Mark(tone: \.inkTertiary) { Glyph(path: StashGlyph.path(symbol) ?? Icon.folder.path) }
                Text(verbatim: title).designText(\.ink, size: Tokens.TextSize.body, weight: .medium).lineLimit(1)
                Spacer(minLength: 0)
                Counter(value: Format.number(count))
                Glyph.small(.chevron)
                    .foregroundStyle(appearance.color(\.inkTertiary))
                    .rotationEffect(.degrees(isOpen ? SheetValues.halfTurn : 0))
            }
            .padding(.horizontal, Raster.rowInset)
            .frame(height: Raster.head)
            .frame(maxWidth: .infinity)
            .background(appearance.color(\.well), in: RoundedRectangle(cornerRadius: Tokens.Radius.row, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: Tokens.Radius.row, style: .continuous)
                .strokeBorder(appearance.color(\.line), lineWidth: Tokens.Size.hairline))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

private struct StackRow: View {
    let item: Item
    let selected: Bool
    @Environment(AppState.self) private var app
    @Environment(\.appearance) private var appearance

    var body: some View {
        LaneRow(path: StashGlyph.path(MainCategory.symbol(for: item.mainCategory)),
                label: Text(verbatim: item.name.isEmpty ? String(item.position) : item.name), selected: selected,
                count: item.countText(appearance),
                countTone: selected ? \.onInverseSecondary : item.isBelowMinimum ? \.signal : \.inkTertiary) {
            app.select(item.position)
            app.reveal(false)
        }
        .simultaneousGesture(TapGesture(count: 2).onEnded { app.reveal(true) })
        .itemDraggable(item)
    }
}
