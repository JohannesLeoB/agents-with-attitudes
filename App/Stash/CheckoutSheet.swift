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
    let nextReceiptNumber: Int

    @Environment(AppState.self) private var app
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var recipient = ""
    @State private var note = ""

    var body: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.step12) {
            Text("Ausgeben").font(.face(Tokens.TextSize.title, weight: Tokens.Weight.medium)).foregroundStyle(appearance.color(\.ink))
            Text("Beleg \(String(format: "%04d", nextReceiptNumber)) · \(lines.count) Positionen aus „\(basket.name)“")
                .font(.face(Tokens.TextSize.small)).foregroundStyle(appearance.color(\.inkTertiary))

            InputField(text: $recipient, placeholder: appearance.text("stash.field.recipient"), labelKey: "stash.field.recipient")
            InputField(text: $note, placeholder: appearance.text("stash.field.note"), labelKey: "stash.field.note")

            VStack(alignment: .leading, spacing: CGFloat(Tokens.Spacing.step4)) {
                ForEach(lines) { line in
                    let item = items.first { $0.position == line.position }
                    HStack {
                        Text("\(line.qty) \(item?.unit ?? "")").font(.face(Tokens.TextSize.body, weight: Tokens.Weight.medium)).monospacedDigit().frame(width: CGFloat(Tokens.Size.columnNumber), alignment: .trailing)
                        Text("#\(line.position) \(item?.name ?? "")").font(.face(Tokens.TextSize.body)).lineLimit(1)
                    }
                }
            }
            .padding(Tokens.Spacing.step12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(appearance.color(\.well), in: RoundedRectangle(cornerRadius: Tokens.Radius.row, style: .continuous))

            HStack {
                Spacer()
                TextButton(label: appearance.text("text.common.cancel"), kind: .quiet) { dismiss() }.keyboardShortcut(.cancelAction)
                TextButton(label: appearance.text("stash.checkout.run"), kind: .accent) { run() }
                    .keyboardShortcut(.defaultAction)
                    .disabled(recipient.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
        .padding(Tokens.Spacing.step20)
        .frame(width: CGFloat(Tokens.Size.sheetWidth))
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
