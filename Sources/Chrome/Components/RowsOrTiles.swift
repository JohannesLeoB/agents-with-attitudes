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

public struct RowsGroup<Item: Identifiable>: Identifiable {
    public let id: String
    let label: Text?
    let items: [Item]

    public init(id: String, label: Text?, items: [Item]) {
        self.id = id
        self.label = label
        self.items = items
    }
}

public struct RowsOrTiles<Item: Identifiable, Row: View, Tile: View>: View {
    let groups: [RowsGroup<Item>]
    let layout: RowsLayout
    let size: OverviewSize
    let row: (Item) -> Row
    let tile: (Item) -> Tile

    public init(items: [Item], layout: RowsLayout, size: OverviewSize = .medium, @ViewBuilder row: @escaping (Item) -> Row,
                @ViewBuilder tile: @escaping (Item) -> Tile) {
        self.init(groups: [RowsGroup(id: "", label: nil, items: items)], layout: layout, size: size, row: row, tile: tile)
    }

    public init(groups: [RowsGroup<Item>], layout: RowsLayout, size: OverviewSize = .medium, @ViewBuilder row: @escaping (Item) -> Row,
                @ViewBuilder tile: @escaping (Item) -> Tile) {
        self.groups = groups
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
                    ForEach(groups) { group in
                        if let label = group.label { SectionHead(text: label) }
                        ForEach(group.items) { row($0) }
                    }
                }
                .padding(.horizontal, Raster.listInset)
                .padding(.vertical, Raster.contentTop)
            case .tiles:
                LazyVGrid(columns: [GridItem(.adaptive(minimum: CGFloat(size.tileMinWidth)), spacing: Raster.listInset, alignment: .top)],
                          spacing: Raster.listInset) {
                    ForEach(groups) { group in
                        Section {
                            ForEach(group.items) { tile($0) }
                        } header: {
                            if let label = group.label { SectionHead(text: label) }
                        }
                    }
                }
                .padding(.horizontal, Raster.listInset)
                .padding(.top, Raster.onFirstLine(Raster.head))
                .padding(.bottom, Raster.listInset)
            }
        }
        .scrollEdge()
    }
}
