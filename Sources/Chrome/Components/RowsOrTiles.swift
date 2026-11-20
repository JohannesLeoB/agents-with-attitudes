import Core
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
    public static func layout(_ layout: RowsLayout, appearance: Appearance, toggle: @escaping () -> Void) -> HeadTool {
        HeadTool(help: appearance.string(layout == .tiles ? "chrome.layout.rows" : "chrome.layout.tiles"), glyph: .grid, selected: layout == .tiles,
                 action: toggle)
    }
}

public struct RowsGroup<Item: Identifiable>: Identifiable {
    public let id: String
    let label: Text?
    let detail: Text?
    let items: [Item]

    public init(id: String, label: Text?, detail: Text? = nil, items: [Item]) {
        self.id = id
        self.label = label
        self.detail = detail
        self.items = items
    }
}

public struct RowsWindow {
    let shown: Int
    let rowEstimate: Double
    let tileEstimate: Double
    let more: () -> Void

    public init(shown: Int, rowEstimate: Double, tileEstimate: Double, more: @escaping () -> Void) {
        self.shown = shown
        self.rowEstimate = rowEstimate
        self.tileEstimate = tileEstimate
        self.more = more
    }
}

public struct RowsOrTiles<Item: Identifiable, Row: View, Tile: View>: View {
    let groups: [RowsGroup<Item>]
    let layout: RowsLayout
    let size: OverviewSize
    let window: RowsWindow?
    let row: (Item) -> Row
    let tile: (Item) -> Tile
    @State private var width = 0.0

    public init(items: [Item], layout: RowsLayout, size: OverviewSize = .medium, window: RowsWindow? = nil,
                @ViewBuilder row: @escaping (Item) -> Row, @ViewBuilder tile: @escaping (Item) -> Tile) {
        self.init(groups: [RowsGroup(id: "", label: nil, items: items)], layout: layout, size: size, window: window, row: row, tile: tile)
    }

    public init(groups: [RowsGroup<Item>], layout: RowsLayout, size: OverviewSize = .medium, window: RowsWindow? = nil,
                @ViewBuilder row: @escaping (Item) -> Row, @ViewBuilder tile: @escaping (Item) -> Tile) {
        self.groups = groups
        self.layout = layout
        self.size = size
        self.window = window
        self.row = row
        self.tile = tile
    }

    private var total: Int { groups.reduce(0) { $0 + $1.items.count } }

    private var windowed: [RowsGroup<Item>] {
        guard let window else { return groups }
        var budget = window.shown
        var kept: [RowsGroup<Item>] = []
        for group in groups where budget > 0 {
            let items = Array(group.items.prefix(budget))
            budget -= items.count
            kept.append(RowsGroup(id: group.id, label: group.label, detail: group.detail, items: items))
        }
        return kept
    }

    private var columns: Int {
        let minimum = size.tileMinWidth + Double(Raster.listInset)
        return max(1, Int((width - Double(Raster.listInset)) / minimum))
    }

    private var spacer: Double {
        guard let window else { return 0 }
        switch layout {
        case .rows:
            return ListWindowEngine.spacer(count: total, window: window.shown, estimate: window.rowEstimate)
        case .tiles:
            let rest = max(0, total - window.shown)
            let lines = (rest + columns - 1) / columns
            return Double(lines) * (window.tileEstimate + Double(Raster.listInset))
        }
    }

    public var body: some View {
        let shown = windowed
        let spacer = spacer
        ScrollView {
            switch layout {
            case .rows:
                LazyVStack(spacing: 0) {
                    ForEach(shown) { group in
                        if let label = group.label { SectionHead(text: label, detail: group.detail) }
                        ForEach(group.items) { row($0) }
                    }
                    if spacer > 0 { Color.clear.frame(height: CGFloat(spacer)).accessibilityHidden(true) }
                }
                .padding(.horizontal, Raster.listInset)
                .padding(.vertical, Raster.contentTop)
            case .tiles:
                LazyVGrid(columns: [GridItem(.adaptive(minimum: CGFloat(size.tileMinWidth)), spacing: Raster.listInset, alignment: .top)],
                          spacing: Raster.listInset) {
                    ForEach(shown) { group in
                        Section {
                            ForEach(group.items) { tile($0) }
                        } header: {
                            if let label = group.label { SectionHead(text: label, detail: group.detail) }
                        }
                    }
                }
                .padding(.horizontal, Raster.listInset)
                .padding(.top, Raster.onFirstLine(Raster.head))
                .padding(.bottom, Raster.listInset + CGFloat(spacer))
            }
        }
        .scrollEdge()
        .onGeometryChange(for: Double.self) { Double($0.size.width) } action: { width = $0 }
        .loadsAhead(spacer: spacer) { if let window, window.shown < total { window.more() } }
    }
}
