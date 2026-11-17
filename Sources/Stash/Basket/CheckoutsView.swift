import Shell
import Core
import Chrome
import Design
import SwiftUI
import SwiftData
import AppKit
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

struct ReceiptDetailView: View {
    let checkout: Checkout
    let lines: [CheckoutLine]
    let items: [Item]

    @Environment(\.appearance) private var appearance
    @Environment(\.desk) private var desk
    @Environment(AppState.self) private var app
    @Environment(\.modelContext) private var context
    @State private var confirmRevert = false
    @State private var scrolled = false

    private var myLines: [CheckoutLine] { lines.filter { $0.checkoutUID == checkout.uid } }

    var body: some View {
        let title = appearance.format("stash.receipt.title", String(format: "%04d", checkout.receiptNumber))
        VStack(spacing: 0) {
            LaneHead(scrolled: scrolled, lane: .trailing, fold: StashFold.lane(desk, .trailing, title)) {
                HeaderTitle(text: Text(verbatim: title), help: Text(verbatim: StashText.join([title, checkout.recipient])))
            } actions: {
                SymbolButton(help: appearance.string("stash.receipt.save"), glyph: .save) { save() }
                SymbolButton(help: appearance.string("stash.receipt.revert"), glyph: .reply, disabled: checkout.reverted) { confirmRevert = true }
            }
            ScrollView {
                Text(CheckoutEngine.receipt(checkout, lines: myLines, items: items))
                    .font(.system(size: Tokens.TextSize.body, design: .monospaced))
                    .foregroundStyle(appearance.color(\.ink))
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, Raster.markEdge)
                    .padding(.vertical, Raster.contentTop)
            }
            .scrollEdge($scrolled)
        }
        .confirmationDialog("Beleg zurückbuchen?", isPresented: $confirmRevert) {
            Button("Zurückbuchen") { revert() }
        } message: {
            Text("Alle Mengen von Beleg \(String(format: "%04d", checkout.receiptNumber)) kommen zurück in den Bestand.")
        }
    }

    private func revert() {
        app.trace("checkout.revert")
        do {
            try CheckoutEngine.revert(checkout, lines: myLines, items: items, context: context)
            app.notify("Beleg zurückgebucht")
        } catch { app.fail(error, title: "Rückbuchung nicht möglich") }
    }

    private func save() {
        app.trace("receipt.save")
        let panel = NSSavePanel()
        panel.title = "Beleg speichern"
        panel.allowedContentTypes = [.plainText]
        panel.nameFieldStringValue = "Beleg-\(String(format: "%04d", checkout.receiptNumber)).txt"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try CheckoutEngine.receipt(checkout, lines: myLines, items: items).write(to: url, atomically: true, encoding: .utf8)
            app.notify("Beleg gespeichert")
        } catch { app.fail(error, title: "Speichern fehlgeschlagen") }
    }
}
