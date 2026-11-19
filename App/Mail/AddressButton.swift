import AppKit
import Chrome
import Core
import Design
import Mail
import PDFKit
import QuickLookUI
import SwiftUI
import UniformTypeIdentifiers
import WebKit

struct AddressButton<Label: View>: View {
    @Environment(\.appearance) private var appearance
    let action: () -> Void
    @ViewBuilder let label: Label
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            label
                .padding(.horizontal, CGFloat(Tokens.Spacing.step8))
                .frame(height: CGFloat(Tokens.Size.addressPillHeight))
                .background(Capsule().fill(hovering ? appearance.color(\.hover) : Color.clear))
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .padding(.leading, -CGFloat(Tokens.Spacing.step8))
        .onHover { hovering = $0 }
    }
}
