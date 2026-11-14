import SwiftUI
import SwiftData

struct StockTab: View {
    @Bindable var item: Item
    let allItems: [Item]

    @Environment(AppState.self) private var app
    @Environment(\.modelContext) private var context
    @State private var reason = ""
    @State private var targetText = ""

    var body: some View {
        SectionCard(title: "Bestand", symbol: "number") {
            HStack(alignment: .firstTextBaseline) {
                QuantityScrubber(item: item, disabled: item.status.blocksStock) { change(by: $0) }
                if !item.isQuantityConfirmed { Badge(text: "geschätzt") }
                Spacer()
            }
            if let note = item.quantityNote { Text(note).font(.alfaSmall).foregroundStyle(Tok.C.ink3) }
            if item.minQuantity > 0 {
                Text(item.isBelowMinimum ? "Unter dem Mindestbestand von \(item.minQuantity)." : "Mindestbestand \(item.minQuantity).")
                    .font(.alfaSmall).foregroundStyle(item.isBelowMinimum ? Tok.C.signal : Tok.C.ink3)
            }
            if item.status.blocksStock {
                Label("\(item.status.title): Bestand ist gesperrt.", systemImage: "lock")
                    .font(.alfaSmall).foregroundStyle(Tok.C.signal)
            }
        }

        SectionCard(title: "Ändern", symbol: "plusminus") {
            TextField("Begründung (optional)", text: $reason).alfaField()
            HStack(spacing: Tok.Space.step8) {
                ForEach([-10, -1, 1, 10], id: \.self) { delta in
                    Button(delta > 0 ? "+\(delta)" : "\(delta)") { change(by: delta) }
                        .buttonStyle(.alfa(.secondary))
                        .disabled(item.status.blocksStock)
                }
                Spacer(minLength: 0)
            }
            HStack(spacing: Tok.Space.step8) {
                TextField("Bestand setzen auf …", text: $targetText).alfaField().frame(maxWidth: .infinity)
                    .onSubmit { setTarget() }
                Button("Setzen") { setTarget() }
                    .buttonStyle(.alfa(.secondary))
                    .disabled(Int(targetText) == nil || item.status.blocksStock)
                    .fixedSize()
            }
            HStack(spacing: Tok.Space.step8) {
                Spacer(minLength: 0)
                Button { undo() } label: { Label("Letzte Buchung rückgängig", systemImage: "arrow.uturn.backward") }
                    .buttonStyle(.alfa(.quiet))
                    .disabled(item.status.blocksStock)
            }
        }

        SectionCard(title: "Mindest- und Sollbestand", symbol: "arrow.down.to.line") {
            StockRangeSlider(quantity: item.quantity, unit: item.unit, minimum: $item.minQuantity, target: $item.targetQuantity) {
                app.trace("stock.range")
                context.saveLogged()
            }
            HStack(spacing: Tok.Space.step12) {
                Stepper("Mindest \(item.minQuantity)", value: Binding(get: { item.minQuantity }, set: { setMinimum($0) }), in: 0...100_000)
                    .font(.alfaSmall).fixedSize()
                Stepper("Soll \(item.targetQuantity)", value: Binding(get: { item.targetQuantity }, set: { setTarget($0) }), in: 0...100_000)
                    .font(.alfaSmall).fixedSize()
                Spacer(minLength: 0)
            }
        }
    }

    private func setMinimum(_ value: Int) {
        let range = StockRange(minimum: item.minQuantity, target: item.targetQuantity).moving(.minimum, to: value)
        item.minQuantity = range.minimum
        item.targetQuantity = range.target
        context.saveLogged()
    }

    private func setTarget(_ value: Int) {
        let range = StockRange(minimum: item.minQuantity, target: item.targetQuantity).moving(.target, to: value)
        item.minQuantity = range.minimum
        item.targetQuantity = range.target
        context.saveLogged()
    }

    private var reasonText: String {
        let text = reason.trimmingCharacters(in: .whitespacesAndNewlines)
        return text.isEmpty ? "Manuelle Änderung" : text
    }

    private func change(by delta: Int) {
        app.trace("stock.change")
        do {
            try StockEngine.adjust(item, by: delta, text: reasonText, context: context)
            app.notify("Bestand: \(item.quantity) \(item.unit)")
        } catch { app.fail(error) }
    }

    private func setTarget() {
        app.trace("stock.set")
        guard let value = Int(targetText) else { return }
        do {
            try StockEngine.set(item, to: value, text: reason.isEmpty ? "Bestand gesetzt" : reasonText, context: context)
            targetText = ""
            app.notify("Bestand: \(item.quantity) \(item.unit)")
        } catch { app.fail(error) }
    }

    private func undo() {
        app.trace("stock.undo")
        do {
            try StockEngine.undoLast(item, context: context)
            app.notify("Rückgängig: \(item.quantity) \(item.unit)")
        } catch { app.fail(error, title: "Rückgängig nicht möglich") }
    }
}

struct HistoryTab: View {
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
                Text("Noch keine Bestandsänderung.").font(.alfaBody).foregroundStyle(Tok.C.ink3)
            }
            ForEach(entries) { entry in
                HStack(alignment: .firstTextBaseline, spacing: Tok.Space.step8) {
                    Text(entry.delta > 0 ? "+\(entry.delta)" : "\(entry.delta)")
                        .font(.alfaBodyMedium).monospacedDigit()
                        .foregroundStyle(entry.delta < 0 ? Tok.C.signal : Tok.C.ink)
                        .frame(width: Tok.Space.step44, alignment: .trailing)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(entry.text).font(.alfaBody).foregroundStyle(Tok.C.ink)
                            .strikethrough(entry.reverted)
                        Text("\(entry.date.formatted(date: .abbreviated, time: .shortened)) · \(entry.who) · danach \(entry.after)")
                            .font(.alfaSmall).foregroundStyle(Tok.C.ink3)
                    }
                    Spacer(minLength: 0)
                }
                .opacity(entry.reverted ? 0.5 : 1)
            }
        }
    }
}
