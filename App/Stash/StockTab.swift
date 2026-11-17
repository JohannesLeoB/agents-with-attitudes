import Chrome
import Design
import Stash
import SwiftData
import SwiftUI

struct StockTab: View {
    @Environment(\.appearance) private var appearance
    @Bindable var item: Item

    @Environment(AppState.self) private var app
    @Environment(\.modelContext) private var context
    @State private var reason = ""
    @State private var targetText = ""

    var body: some View {
        SectionHead(text: appearance.text("stash.stock.title"))
            .padding(.horizontal, Raster.listInset)
        VStack(alignment: .leading, spacing: Raster.listInset) {
            HStack(alignment: .firstTextBaseline) {
                QuantityScrubber(item: item, disabled: item.status.blocksStock) { change(by: $0) }
                if !item.isQuantityConfirmed { StageChip(label: appearance.text("stash.stock.estimated")) }
                Spacer()
            }
            if let note = item.quantityNote {
                Text(verbatim: note).designText(\.inkTertiary, size: Tokens.TextSize.small)
            }
            if item.minQuantity > 0 {
                Text(verbatim: appearance.format(item.isBelowMinimum ? "stash.stock.below" : "stash.stock.minimum", String(item.minQuantity)))
                    .designText(item.isBelowMinimum ? \.signal : \.inkTertiary, size: Tokens.TextSize.small)
            }
            if item.status.blocksStock {
                Text(verbatim: appearance.format("stash.stock.locked", item.status.title))
                    .designText(\.signal, size: Tokens.TextSize.small)
            }
        }
        .padding(.horizontal, Raster.markEdge)

        SectionHead(text: appearance.text("stash.stock.change"))
            .padding(.horizontal, Raster.listInset)
        VStack(alignment: .leading, spacing: Raster.listInset) {
            InputField(text: $reason, placeholder: appearance.text("stash.field.reason"), labelKey: "stash.field.reason")
            HStack(spacing: CGFloat(Tokens.Spacing.step8)) {
                ForEach(StockSteps.deltas, id: \.self) { delta in
                    TextButton(label: Text(verbatim: StockSteps.signed(delta)), kind: .neutral) { change(by: delta) }
                        .disabled(item.status.blocksStock)
                }
                Spacer(minLength: 0)
            }
            HStack(spacing: CGFloat(Tokens.Spacing.step8)) {
                InputField(text: $targetText, placeholder: appearance.text("stash.field.target"), labelKey: "stash.field.target")
                    .onSubmit { setTarget() }
                TextButton(label: appearance.text("stash.stock.set"), kind: .neutral) { setTarget() }
                    .disabled(Int(targetText) == nil || item.status.blocksStock)
                    .fixedSize()
            }
            HStack(spacing: CGFloat(Tokens.Spacing.step8)) {
                Spacer(minLength: 0)
                TextButton(label: appearance.text("stash.stock.undo"), kind: .quiet) { undo() }
                    .disabled(item.status.blocksStock)
            }
        }
        .padding(.horizontal, Raster.markEdge)

        SectionHead(text: appearance.text("stash.stock.range"))
            .padding(.horizontal, Raster.listInset)
        VStack(alignment: .leading, spacing: Raster.listInset) {
            StockRangeSlider(quantity: item.quantity, unit: item.unit, minimum: $item.minQuantity, target: $item.targetQuantity) {
                app.trace("stock.range")
                context.saveLogged()
            }
            HStack(spacing: CGFloat(Tokens.Spacing.step12)) {
                Stepper(appearance.format("stash.stock.minimumStep", String(item.minQuantity)),
                        value: Binding(get: { item.minQuantity }, set: { setMinimum($0) }), in: StockSteps.range)
                    .font(.face(Tokens.TextSize.small)).fixedSize()
                Stepper(appearance.format("stash.stock.targetStep", String(item.targetQuantity)),
                        value: Binding(get: { item.targetQuantity }, set: { setTarget($0) }), in: StockSteps.range)
                    .font(.face(Tokens.TextSize.small)).fixedSize()
                Spacer(minLength: 0)
            }
        }
        .padding(.horizontal, Raster.markEdge)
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
        return text.isEmpty ? appearance.string("stash.stock.manual") : text
    }

    private func change(by delta: Int) {
        app.trace("stock.change")
        do {
            try StockEngine.adjust(item, by: delta, text: reasonText, context: context)
            app.notify(appearance.format("stash.stock.now", item.quantityText))
        } catch { app.fail(error) }
    }

    private func setTarget() {
        app.trace("stock.set")
        guard let value = Int(targetText) else { return }
        do {
            try StockEngine.set(item, to: value, text: reason.isEmpty ? appearance.string("stash.stock.setReason") : reasonText, context: context)
            targetText = ""
            app.notify(appearance.format("stash.stock.now", item.quantityText))
        } catch { app.fail(error) }
    }

    private func undo() {
        app.trace("stock.undo")
        do {
            try StockEngine.undoLast(item, context: context)
            app.notify(appearance.format("stash.stock.undone", item.quantityText))
        } catch { app.fail(error, title: appearance.string("stash.stock.undoFailed")) }
    }
}
