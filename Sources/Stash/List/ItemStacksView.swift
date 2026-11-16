import SwiftUI

struct ItemStacksView: View {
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
            VStack(spacing: Tok.Space.step16) {
                ForEach(groups, id: \.title) { group in
                    stack(group.title, group.items)
                }
            }
            .padding(Tok.Space.step12)
        }
    }

    private func stack(_ title: String, _ list: [Item]) -> some View {
        let isOpen = expanded.contains(title)
        let backCount = isOpen ? 0 : min(list.count - 1, 2)
        return VStack(spacing: 0) {
            ZStack(alignment: .top) {
                ForEach((0..<backCount).reversed(), id: \.self) { index in
                    RoundedRectangle(cornerRadius: Tok.Radius.card, style: .continuous)
                        .fill(Tok.C.well)
                        .overlay(RoundedRectangle(cornerRadius: Tok.Radius.card, style: .continuous)
                            .strokeBorder(Tok.C.line, lineWidth: Tok.Size.hairline))
                        .frame(height: Tok.Size.headerHeight)
                        .padding(.horizontal, CGFloat(index + 1) * Tok.Size.stackDropOffset)
                        .offset(y: CGFloat(index + 1) * Tok.Size.stackDropOffset)
                        .opacity(1 - Double(index) * 0.25)
                }
                header(title, symbol: symbol(for: title, list), count: list.count, isOpen: isOpen)
            }
            .padding(.bottom, CGFloat(backCount) * Tok.Size.stackDropOffset)

            if isOpen {
                VStack(spacing: 2) {
                    ForEach(list) { item in StackRow(item: item, selected: app.selectedPosition == item.position) }
                }
                .padding(.top, Tok.Space.step8)
                .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: Tok.Motion.stackLift), value: isOpen)
    }

    private func symbol(for title: String, _ list: [Item]) -> String {
        guard app.groupBy == .category, let first = list.first else { return "square.stack" }
        return MainCategory.symbol(for: first.mainCategory)
    }

    private func header(_ title: String, symbol: String, count: Int, isOpen: Bool) -> some View {
        Button {
            if isOpen { expanded.remove(title) } else { expanded.insert(title) }
        } label: {
            HStack(spacing: Tok.Space.step8) {
                Image(systemName: symbol).font(.system(size: 14, weight: .light)).foregroundStyle(Tok.C.ink2)
                Text(title).font(.alfaBodyMedium).foregroundStyle(Tok.C.ink).lineLimit(1)
                Spacer()
                Text("\(count)").font(.alfaSmall).monospacedDigit().foregroundStyle(Tok.C.ink3)
                Image(systemName: "chevron.down").font(.system(size: 10)).foregroundStyle(Tok.C.ink3)
                    .rotationEffect(.degrees(isOpen ? 180 : 0))
            }
            .padding(.horizontal, Tok.Space.step16)
            .frame(height: Tok.Size.headerHeight)
            .frame(maxWidth: .infinity)
            .background(Tok.C.well, in: RoundedRectangle(cornerRadius: Tok.Radius.card, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: Tok.Radius.card, style: .continuous)
                .strokeBorder(Tok.C.line, lineWidth: Tok.Size.hairline))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

private struct StackRow: View {
    let item: Item
    let selected: Bool
    @Environment(AppState.self) private var app
    @State private var hovering = false

    var body: some View {
        HStack(spacing: Tok.Space.step8) {
            ItemThumbnail(item: item, size: 28)
            Text(item.name.isEmpty ? "Ohne Namen" : item.name)
                .font(.alfaBody).foregroundStyle(Tok.C.ink).lineLimit(1)
            Spacer(minLength: 4)
            Text((item.isQuantityConfirmed ? "" : "ca. ") + item.quantityText)
                .font(.alfaSmall).monospacedDigit().foregroundStyle(Tok.C.ink3)
        }
        .padding(.horizontal, Tok.Space.step8)
        .frame(height: Tok.Size.rowHeight)
        .contentShape(Rectangle())
        .rowBackground(selected: selected, hovering: hovering)
        .onHover { hovering = $0 }
        .onTapGesture {
            app.select(item.position)
            app.reveal(false)
        }
        .simultaneousGesture(TapGesture(count: 2).onEnded { app.reveal(true) })
        .accessibilityAddTraits(.isButton)
        .itemDraggable(item)
    }
}
