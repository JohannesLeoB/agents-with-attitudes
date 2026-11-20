import Chrome
import Core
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
        SectionHead(text: appearance.text("stash.history.title"))
            .padding(.horizontal, Raster.listInset)
        VStack(alignment: .leading, spacing: Raster.listInset) {
            if entries.isEmpty {
                Text(verbatim: appearance.string("stash.history.empty")).designText(\.inkTertiary, size: Tokens.TextSize.body)
            }
            ForEach(entries) { entry in
                HStack(alignment: .firstTextBaseline, spacing: CGFloat(Tokens.Spacing.step8)) {
                    Text(verbatim: StockSteps.signed(entry.delta))
                        .designText(entry.delta < 0 ? \.signal : \.ink, size: Tokens.TextSize.body, weight: .medium)
                        .monospacedDigit()
                        .frame(width: CGFloat(Tokens.Spacing.step44), alignment: .trailing)
                    VStack(alignment: .leading, spacing: 0) {
                        Text(verbatim: entry.reason.map { appearance.string($0.key) } ?? entry.text).designText(\.ink, size: Tokens.TextSize.body)
                            .strikethrough(entry.reverted)
                        Text(verbatim: Format.join([entry.date.formatted(date: .abbreviated, time: .shortened), entry.who,
                                                       entry.reason == nil ? "" : entry.text,
                                                       appearance.format("stash.history.after", String(entry.after))]))
                            .designText(\.inkTertiary, size: Tokens.TextSize.small)
                    }
                    Spacer(minLength: 0)
                }
                .opacity(entry.reverted ? Tokens.Opacity.disabled : 1)
            }
        }
        .padding(.horizontal, Raster.markEdge)
    }
}
