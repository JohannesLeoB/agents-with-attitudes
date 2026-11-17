import Chrome
import Design
import Stash
import SwiftData
import SwiftUI

struct ItemTile: View {
    @Environment(\.appearance) private var appearance
    let item: Item
    let selected: Bool
    @State private var hovering = false

    var body: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.step8) {
            ItemThumbnail(item: item, size: 96)
                .frame(maxWidth: .infinity)
            Text(item.name.isEmpty ? "Ohne Namen" : item.name)
                .font(.face(Tokens.TextSize.body, weight: Tokens.Weight.medium)).foregroundStyle(appearance.color(\.ink)).lineLimit(2, reservesSpace: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            HStack {
                Text(StashText.join(["#\(item.position)", item.container])).lineLimit(1).truncationMode(.tail)
                Spacer(minLength: 2)
                Text(item.countText(appearance)).monospacedDigit()
                    .foregroundStyle(item.isBelowMinimum ? appearance.color(\.signal) : appearance.color(\.inkTertiary))
                    .lineLimit(1).fixedSize()
            }
            .font(.face(Tokens.TextSize.small)).foregroundStyle(appearance.color(\.inkTertiary))
        }
        .padding(Raster.rowInset)
        .frame(minHeight: Tokens.Size.overviewTileHeightSmall)
        .background(appearance.color(\.well), in: RoundedRectangle(cornerRadius: Tokens.Radius.row, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: Tokens.Radius.row, style: .continuous)
            .strokeBorder(selected ? appearance.color(\.ink) : Color.clear, lineWidth: Tokens.Size.selectionRingWidth))
        .offset(y: hovering ? -Tokens.Size.tileHoverLift : 0)
        .onHover { hovering = $0 }
        .animation(appearance.ease(Tokens.Duration.hover), value: hovering)
        .contentShape(Rectangle())
    }
}
