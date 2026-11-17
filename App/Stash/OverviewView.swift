import Chrome
import Core
import Design
import Shell
import Stash
import SwiftUI

struct OverviewView: View {
    @Environment(\.appearance) private var appearance
    @Environment(\.desk) private var desk
    @Environment(AppState.self) private var app
    @State private var scrolled = false
    let items: [Item]
    let relationCount: Int
    var basketCount: Int = 0
    var checkoutCount: Int = 0

    private var containerCount: Int { Set(items.map(\.container).filter { !$0.isEmpty }).count }

    private var categoryCounts: [(name: String, count: Int)] {
        (DatasetShape.groups(of: items) + (DatasetShape.hasUngrouped(items) ? [""] : [])).map { name in
            (name: name.isEmpty ? appearance.string("stash.overview.ungrouped") : name, count: items.filter { $0.mainCategory == name }.count)
        }
    }

    var body: some View {
        let title = appearance.string("stash.lane.overview")
        VStack(spacing: 0) {
            LaneHead(scrolled: scrolled, lane: .trailing, fold: StashFold.lane(desk, .trailing, title)) {
                HeaderTitle(text: Text(verbatim: title), help: Text(verbatim: app.datasetName))
            }
            ScrollView {
                VStack(alignment: .leading, spacing: Raster.listInset) {
                    ChipWrapLayout(gap: Raster.listInset) {
                        stat("stash.overview.items", items.count, "doc")
                        stat("stash.overview.containers", containerCount, "shippingbox")
                        stat("stash.overview.relations", relationCount, "link")
                        if DatasetShape.hasElectrical(items) {
                            stat("stash.overview.voltage", items.filter { $0.voltageV != nil }.count, "bolt")
                        }
                        stat("stash.overview.belowMinimum", items.filter(\.isBelowMinimum).count, "arrow.down.to.line")
                        stat("stash.overview.baskets", basketCount, "basket")
                        stat("stash.overview.checkouts", checkoutCount, "tray.full")
                    }
                    SectionHead(text: appearance.text("stash.overview.distribution"))
                    VStack(alignment: .leading, spacing: Raster.listInset) {
                        let maximum = max(1, categoryCounts.map(\.count).max() ?? 1)
                        ForEach(categoryCounts, id: \.name) { entry in
                            HStack(spacing: Raster.gap) {
                                Text(verbatim: entry.name).designText(\.ink, size: Tokens.TextSize.body).lineLimit(1)
                                    .frame(width: CGFloat(Tokens.Size.fieldLabelMinWidth), alignment: .leading)
                                GeometryReader { proxy in
                                    RoundedRectangle(cornerRadius: Tokens.Radius.field)
                                        .fill(appearance.color(\.inkSecondary))
                                        .frame(width: max(Tokens.Size.hairline, proxy.size.width * CGFloat(entry.count) / CGFloat(maximum)))
                                }
                                .frame(height: CGFloat(Tokens.Spacing.step12))
                                Counter(value: Format.number(entry.count))
                            }
                        }
                    }
                    .padding(.horizontal, Raster.rowInset)
                }
                .padding(.horizontal, Raster.listInset)
                .padding(.vertical, Raster.contentTop)
            }
            .scrollEdge($scrolled)
        }
    }

    private func stat(_ key: String, _ value: Int, _ symbol: String) -> some View {
        StatTile(value: Text(verbatim: Format.number(value)), label: appearance.text(key)) {
            Glyph(path: StashGlyph.path(symbol) ?? Icon.doc.path)
        }
    }
}
