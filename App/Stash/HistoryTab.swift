import Chrome
import Design
import Stash
import SwiftData
import SwiftUI

struct HistoryTab: View {
    @Environment(\.appearance) private var appearance
    let position: Int
    @Query private var entries: [StockEntry]

    init(position: Int) {
        self.position = position
        _entries = Query(filter: #Predicate<StockEntry> { $0.itemPosition == position },
                         sort: [SortDescriptor(\.date, order: .reverse)])
    }

    var body: some View {
        SectionCard(title: "Verlauf", symbol: "clock") {
            if entries.isEmpty {
                Text("Noch keine Bestandsänderung.").font(.face(Tokens.TextSize.body)).foregroundStyle(appearance.color(\.inkTertiary))
            }
            ForEach(entries) { entry in
                HStack(alignment: .firstTextBaseline, spacing: Tokens.Spacing.step8) {
                    Text(entry.delta > 0 ? "+\(entry.delta)" : "\(entry.delta)")
                        .font(.face(Tokens.TextSize.body, weight: Tokens.Weight.medium)).monospacedDigit()
                        .foregroundStyle(entry.delta < 0 ? appearance.color(\.signal) : appearance.color(\.ink))
                        .frame(width: Tokens.Spacing.step44, alignment: .trailing)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(entry.text).font(.face(Tokens.TextSize.body)).foregroundStyle(appearance.color(\.ink))
                            .strikethrough(entry.reverted)
                        Text("\(entry.date.formatted(date: .abbreviated, time: .shortened)) · \(entry.who) · danach \(entry.after)")
                            .font(.face(Tokens.TextSize.small)).foregroundStyle(appearance.color(\.inkTertiary))
                    }
                    Spacer(minLength: 0)
                }
                .opacity(entry.reverted ? 0.5 : 1)
            }
        }
    }
}
