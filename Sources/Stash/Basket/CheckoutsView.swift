import SwiftUI
import SwiftData
import AppKit
import UniformTypeIdentifiers

struct CheckoutsView: View {
    let checkouts: [Checkout]
    let lines: [CheckoutLine]
    @Environment(AppState.self) private var app

    var body: some View {
        VStack(spacing: 0) {
            LaneHeader(title: "Ausgaben", subtitle: "\(checkouts.count) Belege") { EmptyView() }
            if checkouts.isEmpty {
                VStack(spacing: Tok.Space.step8) {
                    Image(systemName: "tray").font(.system(size: 24, weight: .light)).foregroundStyle(Tok.C.mark)
                    Text("Noch keine Ausgabe").font(.alfaBodyMedium).foregroundStyle(Tok.C.ink)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    VStack(spacing: 2) {
                        ForEach(checkouts.sorted { $0.receiptNumber > $1.receiptNumber }) { checkout in
                            row(checkout)
                        }
                    }
                    .padding(Tok.Space.step8)
                }
            }
        }
    }

    private func row(_ checkout: Checkout) -> some View {
        let count = lines.filter { $0.checkoutUID == checkout.uid }.count
        return HStack(spacing: Tok.Space.step8) {
            VStack(alignment: .leading, spacing: 0) {
                Text("Beleg \(String(format: "%04d", checkout.receiptNumber)) · \(checkout.recipient)")
                    .font(.alfaBody).foregroundStyle(Tok.C.ink).lineLimit(1)
                Text("\(checkout.date.formatted(date: .abbreviated, time: .shortened)) · \(count) Positionen")
                    .font(.alfaSmall).foregroundStyle(Tok.C.ink3)
            }
            Spacer(minLength: 4)
            if checkout.reverted { Badge(text: "zurückgebucht") }
        }
        .padding(.horizontal, Tok.Space.step12)
        .frame(minHeight: Tok.Space.step44)
        .contentShape(Rectangle())
        .rowBackground(selected: app.selectedCheckoutUID == checkout.uid)
        .onTapGesture { app.selectedCheckoutUID = checkout.uid }
        .accessibilityAddTraits(.isButton)
    }
}

struct ReceiptDetailView: View {
    let checkout: Checkout
    let lines: [CheckoutLine]
    let items: [Item]

    @Environment(AppState.self) private var app
    @Environment(\.modelContext) private var context
    @State private var confirmRevert = false

    private var myLines: [CheckoutLine] { lines.filter { $0.checkoutUID == checkout.uid } }

    var body: some View {
        VStack(spacing: 0) {
            LaneHeader(title: "Beleg \(String(format: "%04d", checkout.receiptNumber))", subtitle: checkout.recipient) {
                Button("Beleg speichern …") { save() }.buttonStyle(.alfa(.secondary))
                Button("Zurückbuchen") { confirmRevert = true }
                    .buttonStyle(.alfa(.secondary))
                    .disabled(checkout.reverted)
            }
            ScrollView {
                Text(CheckoutEngine.receipt(checkout, lines: myLines, items: items))
                    .font(.system(size: Tok.Typo.sizeBody, design: .monospaced))
                    .foregroundStyle(Tok.C.ink)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(Tok.Space.step16)
            }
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
