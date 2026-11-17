import AppKit
import Chrome
import Design
import Shell
import Stash
import SwiftData
import SwiftUI
import UniformTypeIdentifiers

struct ImagePreviewSheet: View {
    @Environment(\.appearance) private var appearance
    let name: String
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: Tokens.Spacing.step12) {
            if let image = ImageStore.image(named: name) {
                Image(nsImage: image).resizable().scaledToFit().frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                Text("Bild nicht gefunden.").font(.face(Tokens.TextSize.body)).foregroundStyle(appearance.color(\.inkTertiary))
            }
            HStack {
                Text(name).font(.face(Tokens.TextSize.small)).foregroundStyle(appearance.color(\.inkTertiary)).lineLimit(1)
                Spacer()
                TextButton(label: Text(verbatim: "Schließen"), kind: .accent) { dismiss() }.keyboardShortcut(.cancelAction)
            }
        }
        .padding(Tokens.Spacing.step20)
        .frame(minWidth: 560, minHeight: 560)
        .background(appearance.color(\.lane))
    }
}
