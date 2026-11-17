import Chrome
import Core
import Design
import Shell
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
            (name: name.isEmpty ? DatasetShape.ungrouped : name, count: items.filter { $0.mainCategory == name }.count)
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
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: CGFloat(Tokens.Size.settingsTileMinWidth)), spacing: Raster.listInset)],
                              spacing: Raster.listInset) {
                        stat("Positionen", items.count, "doc")
                        stat("Container", containerCount, "shippingbox")
                        stat("Beziehungen", relationCount, "link")
                        if DatasetShape.hasElectrical(items) {
                            stat("Mit Spannung", items.filter { $0.voltageV != nil }.count, "bolt")
                        }
                        stat("Unter Minimum", items.filter(\.isBelowMinimum).count, "arrow.down.to.line")
                        stat("Körbe", basketCount, "basket")
                        stat("Ausgaben", checkoutCount, "tray.full")
                    }
                    SectionCard(title: "Verteilung nach Hauptkategorie") {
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
                }
                .padding(.horizontal, Raster.listInset)
                .padding(.vertical, Raster.contentTop)
            }
            .scrollEdge($scrolled)
        }
    }

    private func stat(_ title: String, _ value: Int, _ symbol: String) -> some View {
        HStack(spacing: Raster.markGap) {
            Mark(tone: \.inkTertiary) { Glyph(path: StashGlyph.path(symbol) ?? Icon.doc.path) }
            VStack(alignment: .leading, spacing: 0) {
                Text(verbatim: Format.number(value)).designText(\.ink, size: Tokens.TextSize.body, weight: .medium).monospacedDigit()
                Text(verbatim: title).designText(\.inkTertiary, size: Tokens.TextSize.small).lineLimit(1)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, Raster.rowInset)
        .frame(height: Raster.head)
        .background(appearance.color(\.well), in: RoundedRectangle(cornerRadius: Tokens.Radius.row, style: .continuous))
    }
}
