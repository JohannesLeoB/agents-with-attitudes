import SwiftUI
import SwiftData

struct BasketView: View {
    @Bindable var basket: Basket
    let lines: [BasketLine]
    let items: [Item]
    let checkouts: [Checkout]

    @Environment(AppState.self) private var app
    @Environment(\.modelContext) private var context
    @State private var showCheckout = false
    @State private var showAdd = false

    private var mine: [BasketLine] { lines.filter { $0.basketUID == basket.uid }.sorted { $0.position < $1.position } }

    var body: some View {
        VStack(spacing: 0) {
            LaneHeader(title: basket.name.isEmpty ? "Ohne Namen" : basket.name, subtitle: "\(mine.count) Positionen") {
                Button("Artikel hinzufügen") { showAdd = true }.buttonStyle(.alfa(.secondary))
                Button("Ausgeben …") { showCheckout = true }
                    .buttonStyle(.alfa(.primary))
                    .disabled(mine.isEmpty)
            }
            HStack {
                Text("Name").font(.alfaSmall).foregroundStyle(Tok.C.ink3)
                TextField("Korbname", text: $basket.name).alfaField()
            }
            .padding(Tok.Space.step12)

            if mine.isEmpty {
                VStack(spacing: Tok.Space.step8) {
                    Image(systemName: "basket").font(.system(size: 24, weight: .light)).foregroundStyle(Tok.C.mark)
                    Text("Der Korb ist leer").font(.alfaBodyMedium).foregroundStyle(Tok.C.ink)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    VStack(spacing: 2) {
                        ForEach(mine) { line in row(line) }
                    }
                    .padding(.horizontal, Tok.Space.step8)
                }
            }
        }
        .itemDropTarget { positions in
            StashDropper(items: items, baskets: [basket], basketLines: lines, projects: [], projectLines: [], context: context, app: app)
                .drop(positions, on: .basket(basket.uid))
        }
        .onChange(of: basket.name) { _, _ in context.saveLogged() }
        .sheet(isPresented: $showCheckout) {
            CheckoutSheet(basket: basket, lines: mine, items: items, nextReceiptNumber: (checkouts.map(\.receiptNumber).max() ?? 0) + 1)
        }
        .sheet(isPresented: $showAdd) {
            AddToBasketSheet(basket: basket, items: items)
        }
    }

    private func row(_ line: BasketLine) -> some View {
        let item = items.first { $0.position == line.position }
        let short = (item?.quantity ?? 0) < line.qty
        return HStack(spacing: Tok.Space.step8) {
            if let item { ItemThumbnail(item: item, size: 28) }
            VStack(alignment: .leading, spacing: 0) {
                Text("#\(line.position) \(item?.name ?? "(nicht vorhanden)")").font(.alfaBody).foregroundStyle(Tok.C.ink).lineLimit(1)
                Text(short ? "Nur \(item?.quantity ?? 0) vorhanden" : "vorhanden: \(item?.quantity ?? 0)")
                    .font(.alfaSmall).foregroundStyle(short ? Tok.C.signal : Tok.C.ink3)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            QuantityStepper(value: Binding(get: { line.qty }, set: { line.qty = max(1, $0); context.saveLogged() }))
            AlfaIconButton(symbol: "minus.circle", help: "Aus dem Korb nehmen", tint: Tok.C.signal) {
                context.delete(line)
                context.saveLogged()
            }
        }
        .padding(.horizontal, Tok.Space.step8)
        .frame(minHeight: Tok.Space.step40)
        .contentShape(Rectangle())
        .rowBackground(selected: app.selectedPosition == line.position)
        .onTapGesture { app.select(line.position) }
        .accessibilityAddTraits(.isButton)
    }
}

struct AddToBasketSheet: View {
    let basket: Basket
    let items: [Item]
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var selected: Int?
    @State private var qty = 1

    var body: some View {
        VStack(alignment: .leading, spacing: Tok.Space.step12) {
            Text("Artikel in „\(basket.name)“").font(.alfaTitle).foregroundStyle(Tok.C.ink)
            ItemPickList(items: items, excluded: [], selected: $selected)
            Stepper("Menge: \(qty)", value: $qty, in: 1...100_000).font(.alfaBody)
            HStack {
                Spacer()
                Button("Fertig") { dismiss() }.buttonStyle(.alfa(.quiet)).keyboardShortcut(.cancelAction)
                Button("In den Korb") {
                    if let selected, let item = items.first(where: { $0.position == selected }) {
                        BasketActions.add(item, to: basket, qty: qty, context: context)
                    }
                }
                .buttonStyle(.alfa(.primary)).keyboardShortcut(.defaultAction).disabled(selected == nil)
            }
        }
        .padding(Tok.Space.step20)
        .frame(width: 460, height: 520)
    }
}

struct CheckoutSheet: View {
    let basket: Basket
    let lines: [BasketLine]
    let items: [Item]
    let nextReceiptNumber: Int

    @Environment(AppState.self) private var app
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var recipient = ""
    @State private var note = ""

    var body: some View {
        VStack(alignment: .leading, spacing: Tok.Space.step12) {
            Text("Ausgeben").font(.alfaTitle).foregroundStyle(Tok.C.ink)
            Text("Beleg \(String(format: "%04d", nextReceiptNumber)) · \(lines.count) Positionen aus „\(basket.name)“")
                .font(.alfaSmall).foregroundStyle(Tok.C.ink3)

            TextField("Empfänger (Projekt, Kunde, Person)", text: $recipient).alfaField()
            TextField("Notiz (optional)", text: $note).alfaField()

            VStack(alignment: .leading, spacing: 4) {
                ForEach(lines) { line in
                    let item = items.first { $0.position == line.position }
                    HStack {
                        Text("\(line.qty) \(item?.unit ?? "")").font(.alfaBodyMedium).monospacedDigit().frame(width: 70, alignment: .trailing)
                        Text("#\(line.position) \(item?.name ?? "")").font(.alfaBody).lineLimit(1)
                    }
                }
            }
            .padding(Tok.Space.step12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Tok.C.well, in: RoundedRectangle(cornerRadius: Tok.Radius.row, style: .continuous))

            HStack {
                Spacer()
                Button("Abbrechen") { dismiss() }.buttonStyle(.alfa(.quiet)).keyboardShortcut(.cancelAction)
                Button("Ausgeben") { run() }
                    .buttonStyle(.alfa(.primary)).keyboardShortcut(.defaultAction)
                    .disabled(recipient.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
        .padding(Tok.Space.step20)
        .frame(width: 460)
    }

    private func run() {
        app.trace("checkout.run")
        do {
            let checkout = try CheckoutEngine.checkout(basket: basket, lines: lines, items: items, recipient: recipient,
                                                        note: note, nextReceiptNumber: nextReceiptNumber, context: context)
            dismiss()
            app.selectedCheckoutUID = checkout.uid
            app.workspace = .receipts
            app.notify("Beleg \(String(format: "%04d", checkout.receiptNumber)) erstellt")
        } catch { app.fail(error, title: "Ausgabe nicht möglich") }
    }
}
