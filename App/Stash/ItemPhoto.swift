import Chrome
import Design
import QuickLook
import Stash
import SwiftUI

struct ItemPhoto: View {
    @Environment(\.appearance) private var appearance
    let item: Item
    let images: ImageStore
    @State private var preview: URL?

    var body: some View {
        if let image = item.picture(images), let url = item.pictureURL(images) {
            let shape = RoundedRectangle(cornerRadius: CGFloat(Tokens.Radius.row), style: .continuous)
            Image(nsImage: image)
                .resizable()
                .scaledToFit()
                .frame(maxWidth: .infinity, maxHeight: CGFloat(Tokens.Size.mediaPreviewHeight))
                .background(shape.fill(appearance.color(\.well)))
                .clipShape(shape)
                .contentShape(shape)
                .onTapGesture { preview = url }
                .help(appearance.text("stash.item.photo.preview"))
                .accessibilityAddTraits(.isButton)
                .quickLookPreview($preview)
                .padding(.horizontal, Raster.listInset)
                .padding(.top, Raster.contentTop)
        }
    }
}
