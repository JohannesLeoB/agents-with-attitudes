import Chrome
import Core
import Design
import Shell
import Stash
import SwiftUI

struct OverviewView: View {
    @Environment(\.appearance) private var appearance
    @Environment(\.desk) private var desk
    @Environment(StashState.self) private var app
    @State private var scrolled = false
    let items: [Item]
    let relationCount: Int
    var basketCount: Int = 0
    var checkoutCount: Int = 0

    private var containerCount: Int { Set(items.map(\.container).filter { !$0.isEmpty }).count }

    private var categoryCounts: [(name: String, count: Int)] {
        (DatasetShape.groups(of: items) + (DatasetShape.hasUngrouped(items) ? [""] : [])).map { name in
            (name: name.isEmpty ? appearance.string(ItemGroup.noneKey) : name, count: items.filter { $0.mainCategory == name }.count)
        }
    }

    var body: some View {
        let title = appearance.string("stash.lane.overview")
        VStack(spacing: 0) {
            LaneHead(scrolled: scrolled, fold: desk.map { LaneFold(desk: $0, lane: .trailing, name: title) }) {
                HeaderTitle(text: Text(verbatim: title), help: Text(verbatim: app.datasetName))
            }
            ScrollView {
                VStack(alignment: .leading, spacing: Raster.listInset) {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: CGFloat(Tokens.Size.overviewTileMinWidthSmall)), spacing: Raster.listInset)],
                              alignment: .leading, spacing: Raster.listInset) {
                        stat("stash.overview.items", one: "stash.overview.items.one", items.count, .doc)
                        stat("stash.overview.containers", containerCount, .box)
                        stat("stash.overview.relations", one: "stash.overview.relations.one", relationCount, .link)
                        if DatasetShape.hasElectrical(items) {
                            stat("stash.overview.voltage", items.filter { $0.voltageV != nil }.count, .bolt)
                        }
                        stat("stash.overview.belowMinimum", items.filter(\.isBelowMinimum).count, .belowLine)
                        stat("stash.overview.baskets", one: "stash.overview.baskets.one", basketCount, .basket)
                        stat("stash.overview.checkouts", one: "stash.overview.checkouts.one", checkoutCount, .inbox)
                    }
                    if !items.isEmpty {
                        distribution
                    }
                }
                .padding(.horizontal, Raster.listInset)
                .padding(.vertical, Raster.contentTop)
            }
            .scrollEdge($scrolled)
        }
    }

    @ViewBuilder
    private var distribution: some View {
        let counts = categoryCounts
        SectionHead(text: appearance.text("stash.overview.distribution"))
        let maximum = max(1, counts.map(\.count).max() ?? 1)
        Grid(alignment: .leading, horizontalSpacing: Raster.gap, verticalSpacing: Raster.listInset) {
            ForEach(counts, id: \.name) { entry in
                GridRow {
                    Text(verbatim: entry.name).designText(\.ink).lineLimit(1)
                    GeometryReader { proxy in
                        RoundedRectangle(cornerRadius: Tokens.Radius.field)
                            .fill(appearance.color(\.inkSecondary))
                            .frame(width: max(Tokens.Size.hairline, proxy.size.width * CGFloat(entry.count) / CGFloat(maximum)))
                    }
                    .frame(height: CGFloat(Tokens.Size.overviewBarHeight))
                    Counter(value: Format.number(entry.count))
                }
            }
        }
        .padding(.horizontal, Raster.rowInset)
    }

    private func stat(_ key: String, one: String? = nil, _ value: Int, _ icon: Icon) -> some View {
        StatTile(value: Text(verbatim: Format.number(value)), label: appearance.text(value == 1 ? one ?? key : key)) {
            Glyph(icon)
        }
    }
}
