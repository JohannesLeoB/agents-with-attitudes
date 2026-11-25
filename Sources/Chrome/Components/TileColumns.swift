import Design
import SwiftUI

/// Tiles in as many columns as the width holds, each at least `minimum` wide, a list inset apart.
public struct TileColumns<Tiles: View>: View {
    let minimum: Double
    let alignment: HorizontalAlignment
    let tiles: Tiles

    public init(minimum: Double, alignment: HorizontalAlignment = .center, @ViewBuilder tiles: () -> Tiles) {
        self.minimum = minimum
        self.alignment = alignment
        self.tiles = tiles()
    }

    public var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: CGFloat(minimum)), spacing: Raster.listInset, alignment: .top)], alignment: alignment,
                  spacing: Raster.listInset) {
            tiles
        }
    }
}
