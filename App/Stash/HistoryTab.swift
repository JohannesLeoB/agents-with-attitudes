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
        BlockHead(text: appearance.text("stash.history.title"))
        if entries.isEmpty {
            BlockNote(text: appearance.text("stash.history.empty"))
        }
        ForEach(Array(entries.enumerated()), id: \.element.id) { index, entry in
            FieldRow(label: Text(verbatim: entry.reason.map { appearance.string($0.key) } ?? entry.text).strikethrough(entry.reverted),
                     sub: Text(verbatim: Format.join([Format.day(entry.date, locale: appearance.locale, time: true), entry.who,
                                                      entry.reason == nil ? "" : entry.text,
                                                      appearance.format("stash.history.after", Format.number(entry.after))])),
                     line: index < entries.count - 1) {
                Text(verbatim: StockSteps.signed(entry.delta))
                    .designText(entry.delta < 0 ? \.signal : \.ink, Tokens.TextStyle.bodyEmphasis)
                    .monospacedDigit()
            }
            .opacity(entry.reverted ? Tokens.Opacity.past : 1)
        }
    }
}
