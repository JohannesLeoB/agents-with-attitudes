import Chrome
import Design
import Stash
import SwiftData
import SwiftUI

struct FloatingTileView: View {
    @Environment(\.appearance) private var appearance
    @Environment(StashState.self) private var app
    @State private var origin: CGPoint = .zero

    var body: some View {
        let stage = app.stage
        ZStack(alignment: .topLeading) {
            Color.clear
            if let item = stage.item {
                ItemTile(item: item, images: app.images, selected: false)
                    .frame(width: stage.size.width, height: stage.size.height)
                    .shadow(color: stage.phase == .floating ? appearance.color(\.dragImageShadow) : .clear,
                            radius: Tokens.Size.dragImageShadowBlur / 2, y: Tokens.Size.dragImageShadowOffset)
                    .scaleEffect(stage.scale)
                    .opacity(stage.fading ? 0 : 1)
                    .offset(x: stage.place.x - origin.x, y: stage.place.y - origin.y)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onGeometryChange(for: CGPoint.self) { $0.frame(in: .global).origin } action: { origin = $0 }
    }
}
