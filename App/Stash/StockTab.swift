import Chrome
import Core
import Design
import Stash
import SwiftData
import SwiftUI

struct StockTab: View {
    @Environment(\.appearance) private var appearance
    @Bindable var item: Item

    @Environment(StashState.self) private var app
    @Environment(\.modelContext) private var context
    @State private var reason: StockReason = .incoming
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
                Text(verbatim: appearance.format("stash.stock.locked", appearance.string(item.status.key)))
                    .designText(\.signal, size: Tokens.TextSize.small)
            }
        }
        .padding(.horizontal, Raster.markEdge)

        SectionHead(text: appearance.text("stash.stock.change"))
            .padding(.horizontal, Raster.listInset)
        VStack(alignment: .leading, spacing: Raster.listInset) {
            SegmentedControl(options: StockReason.allCases.map { SegmentOption(id: $0, label: appearance.text($0.key)) }, selection: $reason)
            HStack(spacing: CGFloat(Tokens.Spacing.step8)) {
                ForEach(StockSteps.deltas, id: \.self) { delta in
                    TextButton(label: Text(verbatim: StockSteps.signed(delta)), kind: .neutral) { change(by: delta) }
                        .disabled(item.status.blocksStock)
                }
                Spacer(minLength: 0)
            }
            HStack(spacing: CGFloat(Tokens.Spacing.step8)) {
                InputField(text: $targetText, placeholder: appearance.text("stash.field.target"), labelKey: "stash.field.target")
                    .onSubmit { setQuantity() }
                TextButton(label: appearance.text("stash.stock.set"), kind: .neutral) { setQuantity() }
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
            RangeSlider(lower: $item.minQuantity, upper: $item.targetQuantity, marker: item.quantity,
                        lowerLabel: appearance.text("stash.range.minimum"), upperLabel: appearance.text("stash.range.target"),
                        markerHelp: Text(verbatim: appearance.format("stash.range.quantity", amount(item.quantity))),
                        upperHelp: appearance.text("stash.range.targetHelp"), value: { Text(verbatim: amount($0)) },
                        move: { handle, value, lower, upper in
                            let moved = StockRange(minimum: lower, target: upper).moving(handle == .lower ? .minimum : .target, to: value)
                            return (moved.minimum, moved.target)
                        }) {
                app.trace("stock.range")
                context.saveLogged()
            }
            HStack {
                Text(verbatim: item.minQuantity == 0 ? appearance.string("stash.range.noMinimum")
                     : appearance.format("stash.range.warn", amount(item.minQuantity)))
                Spacer(minLength: CGFloat(Tokens.Spacing.step8))
                Text(verbatim: item.targetQuantity == 0 ? appearance.string("stash.range.noTarget")
                     : appearance.format("stash.range.fill", amount(item.targetQuantity)))
            }
            .designText(\.inkTertiary, size: Tokens.TextSize.small)
            .monospacedDigit()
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

    private func amount(_ value: Int) -> String { StashText.join([Format.number(value), item.unit], separator: " ") }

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

    private func reason(for delta: Int) -> StockReason {
        reason == .incoming || reason == .outgoing ? .of(delta) : reason
    }

    private func change(by delta: Int) {
        app.trace("stock.change")
        reason = reason(for: delta)
        do {
            try StockEngine.adjust(item, by: delta, reason: reason, context: context)
            app.notify(Phrase("stash.stock.now", item.quantityText))
        } catch { app.fail(error) }
    }

    private func setQuantity() {
        app.trace("stock.set")
        guard let value = Int(targetText) else { return }
        do {
            try StockEngine.set(item, to: value, reason: reason == .project ? .project : .correction, context: context)
            targetText = ""
            app.notify(Phrase("stash.stock.now", item.quantityText))
        } catch { app.fail(error) }
    }

    private func undo() {
        app.trace("stock.undo")
        do {
            try StockEngine.undoLast(item, context: context)
            app.notify(Phrase("stash.stock.undone", item.quantityText))
        } catch { app.fail(error, title: Phrase("stash.stock.undoFailed")) }
    }
}
