import Chrome
import Core
import Design
import Shell
import Stash
import SwiftData
import SwiftUI

struct CheckoutSheet: View {
    @Environment(\.appearance) private var appearance
    let basket: Basket
    let lines: [BasketLine]
    let items: [Item]
    let nextNumber: Int

    @Environment(StashState.self) private var app
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var recipient = ""
    @State private var note = ""

    var body: some View {
        DialogSheet(title: appearance.text("stash.checkout.sheet"),
                    lead: Text(verbatim: appearance.format("stash.checkout.lead", Checkout.label(nextNumber), Format.number(lines.count), basket.name)),
                    action: appearance.text("stash.checkout.run"), enabled: !recipient.trimmingCharacters(in: .whitespaces).isEmpty,
                    onClose: { dismiss() }, onAction: run) {
            VStack(alignment: .leading, spacing: CGFloat(Tokens.Spacing.step12)) {
                InputField(text: $recipient, placeholder: appearance.text("stash.field.recipient"), labelKey: "stash.field.recipient")
                InputField(text: $note, placeholder: appearance.text("stash.field.note"), labelKey: "stash.field.note")
                VStack(spacing: 0) {
                    ForEach(lines) { line in
                        let item = items.first { $0.position == line.position }
                        FieldRow(label: Text(verbatim: "#\(line.position) \(item?.name ?? "")"), labelFit: .whole) {
                            Text(verbatim: StashText.join([Format.number(line.qty), item?.unit ?? ""], separator: " "))
                                .designText(size: Tokens.TextSize.body, weight: .medium).monospacedDigit()
                        }
                    }
                }
            }
        }
    }

    private func run() {
        app.trace("checkout.run")
        do {
            let checkout = try CheckoutEngine.checkout(basket: basket, lines: lines, items: items, recipient: recipient,
                                                        note: note, number: nextNumber, context: context)
            dismiss()
            app.selectedCheckoutUID = checkout.uid
            app.workspace = .checkouts
            app.notify(Phrase("stash.checkout.created", Checkout.label(checkout.number)))
        } catch { app.fail(error, title: Phrase("stash.checkout.failed")) }
    }
}
