import AppKit
import Chrome
import Core
import Design
import Shell
import Stash
import SwiftData
import SwiftUI
import UniformTypeIdentifiers

struct CheckoutDetailView: View {
    let checkout: Checkout
    let lines: [CheckoutLine]
    let items: [Item]

    @Environment(\.appearance) private var appearance
    @Environment(\.desk) private var desk
    @Environment(StashState.self) private var app
    @Environment(\.modelContext) private var context
    @State private var scrolled = false

    private var myLines: [CheckoutLine] { lines.filter { $0.checkoutUID == checkout.uid } }

    private var name: String { appearance.format("stash.checkout.title", Checkout.label(checkout.receiptNumber)) }

    var body: some View {
        VStack(spacing: 0) {
            LaneHead(scrolled: scrolled, fold: desk.map { LaneFold(desk: $0, lane: .trailing, name: name) }) {
                HeaderTitle(text: Text(verbatim: name), help: Text(verbatim: Format.join([name, checkout.recipient])))
            } actions: {
                SymbolButton(help: appearance.string("stash.checkout.copy"), glyph: .copy) { copy() }
                SymbolButton(help: appearance.string("stash.checkout.pdf"), glyph: .doc) {
                    StashExport(app: app, appearance: appearance).checkout(text, name: name)
                }
                SymbolButton(help: appearance.string("stash.checkout.save"), glyph: .save) { save() }
                ConfirmPill(question: "stash.checkout.revertQuestion", yes: "stash.checkout.revertAction", appearance: appearance,
                            onYes: { revert() }) {
                    Glyph(.reply)
                }
                .disabled(checkout.reverted)
                .help(Text(verbatim: appearance.string("stash.checkout.revert")))
            }
            ScrollView {
                Text(verbatim: text)
                    .typeStyle(Tokens.TextStyle.body)
                    .monospacedDigit()
                    .foregroundStyle(appearance.color(\.ink))
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, Raster.markEdge)
                    .padding(.vertical, Raster.contentTop)
            }
            .scrollEdge($scrolled)
        }
    }

    private var text: String {
        var output = [
            appearance.format("stash.checkout.sheetHead", app.datasetName, Checkout.label(checkout.receiptNumber)),
            appearance.format("stash.checkout.date", Format.day(checkout.date, locale: appearance.locale, time: true)),
            appearance.format("stash.checkout.recipient", checkout.recipient),
        ]
        if !checkout.basketName.isEmpty { output.append(appearance.format("stash.checkout.basket", checkout.basketName)) }
        if !checkout.note.isEmpty { output.append(appearance.format("stash.checkout.note", checkout.note)) }
        output.append("")
        for line in myLines.sorted(by: { $0.position < $1.position }) {
            let unit = items.first { $0.position == line.position }?.unit ?? ""
            output.append(Format.join([Format.join([Format.number(line.qty), unit], separator: " "), appearance.item(line.position, line.name)]))
        }
        if checkout.reverted, let date = checkout.revertedDate {
            output.append("")
            output.append(appearance.format("stash.checkout.revertedAt", Format.day(date, locale: appearance.locale, time: true)))
        }
        return output.joined(separator: "\n") + "\n"
    }

    private func revert() {
        app.trace("checkout.revert")
        do {
            try CheckoutEngine.revert(checkout, lines: myLines, items: items, context: context)
            app.notify(Phrase("stash.checkout.reverted"))
        } catch { app.fail(error, title: Phrase("stash.checkout.revertFailed")) }
    }

    private func copy() {
        app.trace("receipt.copy")
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        app.notify(Phrase("stash.checkout.copied"))
    }

    private func save() {
        app.trace("receipt.save")
        app.report(SaveFlow.run(title: appearance.string("stash.checkout.save"), name: name + ".txt", types: [.plainText]) {
            try text.write(to: $0, atomically: true, encoding: .utf8)
        })
    }
}
