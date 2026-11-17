import Chrome
import Design
import Stash
import SwiftUI

struct ItemThumbnail: View {
    @Environment(\.appearance) private var appearance
    let item: Item
    var size: CGFloat = 40

    var body: some View {
        let image = ImageStore.image(named: item.imageFile)
        ZStack {
            RoundedRectangle(cornerRadius: min(size * 0.25, Tokens.Radius.row), style: .continuous)
                .fill(appearance.color(\.well))
            if let image {
                Image(nsImage: image)
                    .resizable()
                    .scaledToFit()
                    .padding(size * 0.08)
            } else {
                Image(systemName: ImageStore.symbolName(item.sfSymbol, category: item.mainCategory))
                    .font(.system(size: size * 0.42, weight: .light))
                    .foregroundStyle(appearance.color(\.mark))
            }
        }
        .frame(width: size, height: size)
    }
}
