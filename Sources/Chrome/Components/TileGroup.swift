import Core
import Design
import SwiftUI

/// One group of a tile library: a fold head with the group's count, and its tiles in a grid that fills the lane's width.
public struct TileGroup<Tiles: View>: View {
    @Environment(\.appearance) private var appearance
    let title: Text
    let count: Int
    let open: Bool
    let minimum: Double
    let toggle: () -> Void
    let tiles: Tiles

    public init(title: Text, count: Int, open: Bool, minimum: Double, toggle: @escaping () -> Void, @ViewBuilder tiles: () -> Tiles) {
        self.title = title
        self.count = count
        self.open = open
        self.minimum = minimum
        self.toggle = toggle
        self.tiles = tiles()
    }

    public var body: some View {
        FoldSection(text: title, detail: Text(verbatim: Format.number(count)), open: open,
                    toggle: { withAnimation(appearance.ease(Tokens.Duration.expand)) { toggle() } }) {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: CGFloat(minimum)), spacing: Raster.listInset)], spacing: Raster.listInset) {
                tiles
            }
        }
    }
}
