import SwiftUI

struct ItemTilesView: View {
    let items: [Item]
    @Environment(AppState.self) private var app

    var body: some View {
        ScrollView {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: Tok.Size.overviewTileMinWidthSmall - 40), spacing: Tok.Space.step12)],
                      spacing: Tok.Space.step12) {
                ForEach(items) { item in
                    ItemTile(item: item, selected: app.selectedPosition == item.position)
                        .onTapGesture {
                            app.select(item.position)
                            app.reveal(false)
                        }
                        .simultaneousGesture(TapGesture(count: 2).onEnded { app.reveal(true) })
                        .accessibilityAddTraits(.isButton)
                        .itemDraggable(item)
                }
            }
            .padding(Tok.Space.step12)
        }
    }
}

private struct ItemTile: View {
    let item: Item
    let selected: Bool
    @State private var hovering = false

    var body: some View {
        VStack(alignment: .leading, spacing: Tok.Space.step8) {
            ItemThumbnail(item: item, size: 96)
                .frame(maxWidth: .infinity)
            Text(item.name.isEmpty ? "Ohne Namen" : item.name)
                .font(.alfaBodyMedium).foregroundStyle(Tok.C.ink).lineLimit(2)
                .frame(maxWidth: .infinity, alignment: .leading)
            HStack {
                Text(StashText.join(["#\(item.position)", item.container])).lineLimit(1).truncationMode(.tail)
                Spacer(minLength: 2)
                Text((item.isQuantityConfirmed ? "" : "ca. ") + item.quantityText).monospacedDigit()
                    .foregroundStyle(item.isBelowMinimum ? Tok.C.signal : Tok.C.ink3)
                    .lineLimit(1).fixedSize()
            }
            .font(.alfaSmall).foregroundStyle(Tok.C.ink3)
        }
        .padding(Tok.Space.step12)
        .frame(minHeight: Tok.Size.overviewTileHeightSmall + 24)
        .background(Tok.C.well, in: RoundedRectangle(cornerRadius: Tok.Radius.card, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: Tok.Radius.card, style: .continuous)
            .strokeBorder(selected ? Tok.C.ink : Color.clear, lineWidth: Tok.Size.selectionRingWidth))
        .offset(y: hovering ? -Tok.Size.tileHoverLift : 0)
        .onHover { hovering = $0 }
        .animation(.alfaHover, value: hovering)
        .contentShape(Rectangle())
    }
}
