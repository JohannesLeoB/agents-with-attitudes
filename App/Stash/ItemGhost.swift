import Chrome
import Design
import Stash
import SwiftData
import SwiftUI
import UniformTypeIdentifiers

struct ItemGhost: View {
    @Environment(\.appearance) private var appearance
    let item: Item
    var extra = 0

    var body: some View {
        HStack(spacing: Tokens.Spacing.step8) {
            ItemThumbnail(item: item, size: 36)
            VStack(alignment: .leading, spacing: 0) {
                Text(item.name.isEmpty ? "Ohne Namen" : item.name).font(.face(Tokens.TextSize.body, weight: Tokens.Weight.medium)).foregroundStyle(appearance.color(\.ink)).lineLimit(2)
                Text("#\(item.position) · \(item.quantityText)").font(.face(Tokens.TextSize.small)).foregroundStyle(appearance.color(\.inkTertiary)).lineLimit(1)
            }
            if extra > 0 {
                Text("+\(extra)").font(.face(Tokens.TextSize.small, weight: Tokens.Weight.medium)).foregroundStyle(appearance.color(\.onInverse))
                    .padding(.horizontal, 6).frame(height: 18).background(appearance.color(\.inverse), in: Capsule())
            }
        }
        .padding(Tokens.Spacing.step8)
        .frame(width: 240, alignment: .leading)
        .background(appearance.color(\.sheet), in: RoundedRectangle(cornerRadius: Tokens.Radius.card, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: Tokens.Radius.card, style: .continuous).strokeBorder(appearance.color(\.ghostRing), lineWidth: Tokens.Size.hairline))
        .shadow(color: appearance.color(\.ghostShadow), radius: Tokens.Size.ghostShadowBlur / 2, y: Tokens.Size.ghostShadowOffset)
        .padding(Tokens.Spacing.step12)
    }
}
