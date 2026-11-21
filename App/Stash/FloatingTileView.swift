import Chrome
import Design
import Stash
import SwiftData
import SwiftUI

struct FloatingTileView: View {
    @Environment(StashState.self) private var app

    var body: some View {
        let stage = app.stage
        DragLayer(size: stage.size, place: stage.place, scale: stage.scale, fading: stage.fading, floating: stage.phase == .floating,
                  load: stage.item.map { ItemTile(item: $0, images: app.images, selected: false) })
    }
}
