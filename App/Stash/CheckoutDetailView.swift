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
    @State private var confirmRevert = false
    @State private var scrolled = false

    private var myLines: [CheckoutLine] { lines.filter { $0.checkoutUID == checkout.uid } }

    private var name: String { appearance.format("stash.checkout.title", Checkout.label(checkout.receiptNumber)) }

    var body: some View {
        VStack(spacing: 0) {
            LaneHead(scrolled: scrolled, lane: .trailing, fold: desk.map { LaneFold(desk: $0, lane: .trailing, name: name) }) {
                HeaderTitle(text: Text(verbatim: name), help: Text(verbatim: StashText.join([name, checkout.recipient])))
            } actions: {
                SymbolButton(help: appearance.string("stash.checkout.copy"), glyph: .copy) { copy() }
                SymbolButton(help: appearance.string("stash.checkout.pdf"), glyph: .doc) {
                    StashExport(app: app, appearance: appearance).checkout(text, name: name)
                }
                SymbolButton(help: appearance.string("stash.checkout.save"), glyph: .save) { save() }
                SymbolButton(help: appearance.string("stash.checkout.revert"), glyph: .reply, disabled: checkout.reverted) { confirmRevert = true }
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
        .confirmationDialog(appearance.string("stash.checkout.revertQuestion"), isPresented: $confirmRevert) {
            Button(appearance.string("stash.checkout.revertAction")) { revert() }
        } message: {
            Text(verbatim: appearance.format("stash.checkout.revertText", Checkout.label(checkout.receiptNumber)))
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
            output.append(StashText.join([StashText.join([Format.number(line.qty), unit], separator: " "), "#" + String(line.position), line.name]))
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
        let panel = NSSavePanel()
        panel.title = appearance.string("stash.checkout.save")
        panel.allowedContentTypes = [.plainText]
        panel.nameFieldStringValue = name + ".txt"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try text.write(to: url, atomically: true, encoding: .utf8)
            app.notify(Phrase("stash.checkout.saved"))
        } catch { app.fail(error, title: Phrase("stash.save.failed")) }
    }
}
