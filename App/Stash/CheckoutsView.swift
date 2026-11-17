import AppKit
import Chrome
import Core
import Design
import Shell
import Stash
import SwiftData
import SwiftUI
import UniformTypeIdentifiers

struct CheckoutsView: View {
    let checkouts: [Checkout]
    let lines: [CheckoutLine]
    @Environment(\.appearance) private var appearance
    @Environment(\.desk) private var desk
    @Environment(AppState.self) private var app
    @State private var scrolled = false

    var body: some View {
        let title = appearance.string("stash.receipts.title")
        VStack(spacing: 0) {
            LaneHead(scrolled: scrolled, lane: .center, fold: StashFold.lane(desk, .center, title)) {
                HeaderTitle(text: Text(verbatim: title), count: checkouts.isEmpty ? nil : Format.number(checkouts.count))
            }
            if checkouts.isEmpty {
                ContentPlaceholder(kind: .empty, text: appearance.text("stash.receipts.empty"), glyph: { Glyph(.inbox) }, action: { EmptyView() })
            } else {
                ScrollView {
                    VStack(spacing: 0) {
                        ForEach(checkouts.sorted { $0.receiptNumber > $1.receiptNumber }) { checkout in
                            row(checkout)
                        }
                    }
                    .padding(.horizontal, Raster.listInset)
                    .padding(.vertical, Raster.contentTop)
                }
                .scrollEdge($scrolled)
            }
        }
    }

    private func row(_ checkout: Checkout) -> some View {
        let count = lines.filter { $0.checkoutUID == checkout.uid }.count
        let selected = app.selectedCheckoutUID == checkout.uid
        let number = appearance.format("stash.receipt.title", String(format: "%04d", checkout.receiptNumber))
        return LaneRow(path: checkout.reverted ? StashGlyph.path("arrow.triangle.2.circlepath") : Icon.inbox.path,
                       label: Text(verbatim: StashText.join([number, checkout.recipient])), selected: selected, count: Format.number(count),
                       countTone: selected ? \.onInverseSecondary : \.inkTertiary, action: { app.selectedCheckoutUID = checkout.uid })
            .help(Text(verbatim: checkout.date.formatted(date: .abbreviated, time: .shortened)))
    }
}
