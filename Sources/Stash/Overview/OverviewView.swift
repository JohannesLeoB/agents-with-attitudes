import SwiftUI

struct OverviewView: View {
    @Environment(AppState.self) private var app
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
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text(app.datasetName).font(.alfa(28, weight: Tok.Weight.light)).foregroundStyle(Tok.C.ink)

                LazyVGrid(columns: [GridItem(.adaptive(minimum: 120), spacing: 10)], spacing: 10) {
                    statCard("Positionen", "\(items.count)", "number")
                    statCard("Container", "\(containerCount)", "shippingbox")
                    statCard("Beziehungen", "\(relationCount)", "point.3.connected.trianglepath.dotted")
                    if DatasetShape.hasElectrical(items) {
                        statCard("Mit Spannung", "\(items.filter { $0.voltageV != nil }.count)", "bolt")
                    }
                    statCard("Unter Minimum", "\(items.filter(\.isBelowMinimum).count)", "arrow.down.to.line")
                    statCard("Körbe", "\(basketCount)", "basket")
                    statCard("Ausgaben", "\(checkoutCount)", "tray.full")
                }

                SectionCard(title: "Verteilung nach Hauptkategorie", symbol: "chart.bar") {
                    let maximum = max(1, categoryCounts.map(\.count).max() ?? 1)
                    ForEach(categoryCounts, id: \.name) { entry in
                        HStack {
                            Label(entry.name, systemImage: MainCategory.symbol(for: entry.name == DatasetShape.ungrouped ? "" : entry.name))
                                .font(.alfaBody).foregroundStyle(Tok.C.ink)
                                .frame(width: 170, alignment: .leading)
                            GeometryReader { proxy in
                                RoundedRectangle(cornerRadius: Tok.Radius.field)
                                    .fill(Tok.C.ink.opacity(0.75))
                                    .frame(width: max(2, proxy.size.width * CGFloat(entry.count) / CGFloat(maximum)))
                            }
                            .frame(height: 14)
                            Text("\(entry.count)").font(.alfaSmall).foregroundStyle(Tok.C.ink3).monospacedDigit().frame(width: Tok.Space.step36, alignment: .trailing)
                        }
                    }
                }
            }
            .padding(Tok.Space.step24)
        }
    }

    private func statCard(_ title: String, _ value: String, _ symbol: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Image(systemName: symbol).font(.system(size: 12)).foregroundStyle(Tok.C.mark)
            Text(value).font(.alfa(24, weight: Tok.Weight.light)).monospacedDigit().foregroundStyle(Tok.C.ink)
            Text(title).font(.alfaSmall).foregroundStyle(Tok.C.ink3)
        }
        .padding(Tok.Space.step12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Tok.C.well, in: RoundedRectangle(cornerRadius: Tok.Radius.row + 4, style: .continuous))
    }
}
