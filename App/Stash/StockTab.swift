import Chrome
import Design
import Stash
import SwiftData
import SwiftUI

struct StockTab: View {
    @Environment(\.appearance) private var appearance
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
            if let note = item.quantityNote { Text(note).font(.face(Tokens.TextSize.small)).foregroundStyle(appearance.color(\.inkTertiary)) }
            if item.minQuantity > 0 {
                Text(item.isBelowMinimum ? "Unter dem Mindestbestand von \(item.minQuantity)." : "Mindestbestand \(item.minQuantity).")
                    .font(.face(Tokens.TextSize.small)).foregroundStyle(item.isBelowMinimum ? appearance.color(\.signal) : appearance.color(\.inkTertiary))
            }
            if item.status.blocksStock {
                Label("\(item.status.title): Bestand ist gesperrt.", systemImage: "lock")
                    .font(.face(Tokens.TextSize.small)).foregroundStyle(appearance.color(\.signal))
            }
        }

        SectionCard(title: "Ändern", symbol: "plusminus") {
            InputField(text: $reason, placeholder: appearance.text("stash.field.reason"), labelKey: "stash.field.reason")
            HStack(spacing: Tokens.Spacing.step8) {
                ForEach([-10, -1, 1, 10], id: \.self) { delta in
                    TextButton(label: Text(verbatim: delta > 0 ? "+\(delta)" : "\(delta)"), kind: .neutral) { change(by: delta) }
                        .disabled(item.status.blocksStock)
                }
                Spacer(minLength: 0)
            }
            HStack(spacing: Tokens.Spacing.step8) {
                InputField(text: $targetText, placeholder: appearance.text("stash.field.target"), labelKey: "stash.field.target")
                    .onSubmit { setTarget() }
                TextButton(label: Text(verbatim: "Setzen"), kind: .neutral) { setTarget() }
                    .disabled(Int(targetText) == nil || item.status.blocksStock)
                    .fixedSize()
            }
            HStack(spacing: Tokens.Spacing.step8) {
                Spacer(minLength: 0)
                TextButton(label: Text(verbatim: "Letzte Buchung rückgängig"), kind: .quiet) { undo() }
                    .disabled(item.status.blocksStock)
            }
        }

        SectionCard(title: "Mindest- und Sollbestand", symbol: "arrow.down.to.line") {
            StockRangeSlider(quantity: item.quantity, unit: item.unit, minimum: $item.minQuantity, target: $item.targetQuantity) {
                app.trace("stock.range")
                context.saveLogged()
            }
            HStack(spacing: Tokens.Spacing.step12) {
                Stepper("Mindest \(item.minQuantity)", value: Binding(get: { item.minQuantity }, set: { setMinimum($0) }), in: 0...100_000)
                    .font(.face(Tokens.TextSize.small)).fixedSize()
                Stepper("Soll \(item.targetQuantity)", value: Binding(get: { item.targetQuantity }, set: { setTarget($0) }), in: 0...100_000)
                    .font(.face(Tokens.TextSize.small)).fixedSize()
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
