import Chrome
import Design
import Stash
import SwiftData
import SwiftUI
import UniformTypeIdentifiers

struct DropGlow: ViewModifier {
    let on: Bool
    @Environment(\.appearance) private var appearance

    func body(content: Content) -> some View {
        content
            .overlay {
                if on {
                    RoundedRectangle(cornerRadius: Tokens.Radius.row, style: .continuous)
                        .strokeBorder(appearance.color(\.ink), lineWidth: Tokens.Size.selectionRingWidth)
                        .background(appearance.color(\.hover), in: RoundedRectangle(cornerRadius: Tokens.Radius.row, style: .continuous))
                        .allowsHitTesting(false)
                        .transition(.opacity)
                }
            }
            .scaleEffect(on ? CGFloat(Tokens.Scale.dropTarget) : 1)
            .animation(appearance.still ? nil : .spring(Tokens.Spring.target), value: on)
    }
}
