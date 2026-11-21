import Chrome
import Design
import Stash
import SwiftData
import SwiftUI

struct FloatingTileView: View {
    @Environment(StashState.self) private var app

    var body: some View {
        DragLayer(flight: app.stage.flight) { ItemTile(item: $0, images: app.images, selected: false) }
    }
}
