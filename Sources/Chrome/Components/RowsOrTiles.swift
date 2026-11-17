import Design
import Shell
import SwiftUI

public enum RowsLayout: Sendable {
    case rows
    case tiles

    public static func offered(width: Double) -> Bool { width >= SheetValues.tilesBreakpoint }

    public var toggled: RowsLayout { self == .rows ? .tiles : .rows }
}

extension HeadTool {
    public static func layout(_ layout: RowsLayout, help: String, toggle: @escaping () -> Void) -> HeadTool {
        HeadTool(help: help, glyph: .grid, selected: layout == .tiles, action: toggle)
    }
}

public struct RowsOrTiles<Item: Identifiable, Row: View, Tile: View>: View {
    let items: [Item]
    let layout: RowsLayout
    let size: OverviewSize
    let row: (Item) -> Row
    let tile: (Item) -> Tile

    public init(items: [Item], layout: RowsLayout, size: OverviewSize = .medium, @ViewBuilder row: @escaping (Item) -> Row,
                @ViewBuilder tile: @escaping (Item) -> Tile) {
        self.items = items
        self.layout = layout
        self.size = size
        self.row = row
        self.tile = tile
    }

    public var body: some View {
        ScrollView {
            switch layout {
            case .rows:
                LazyVStack(spacing: 0) {
                    ForEach(items) { row($0) }
                }
                .padding(.horizontal, Raster.listInset)
                .padding(.vertical, Raster.contentTop)
            case .tiles:
                LazyVGrid(columns: [GridItem(.adaptive(minimum: CGFloat(size.tileMinWidth)), spacing: Raster.listInset, alignment: .top)],
                          spacing: Raster.listInset) {
                    ForEach(items) { tile($0) }
                }
                .padding(.horizontal, Raster.listInset)
                .padding(.top, Raster.onFirstLine(Raster.head))
                .padding(.bottom, Raster.listInset)
            }
        }
        .scrollEdge()
    }
}
