import Design
import SwiftUI

private struct ShadowLayers<S: InsettableShape>: ViewModifier {
    @Environment(\.appearance) private var appearance
    let layers: KeyPath<Shadows, [ShadowLayer]>
    let shape: S
    let shown: Bool
    let flipped: Bool

    func body(content: Content) -> some View {
        let visible = appearance.shadows[keyPath: layers].filter { !$0.inset }
        return visible.reduce(AnyView(content)) { view, layer in
            let color = shown ? appearance.paint(layer.color) : Color.clear
            let y = CGFloat(flipped ? -layer.y : layer.y)
            if layer.isContour {
                return AnyView(view.background(shape.fill(color).padding(-CGFloat(layer.spread))))
            }
            if layer.spread != 0 {
                return AnyView(view.background(shape.inset(by: CGFloat(-layer.spread)).fill(color).blur(radius: CGFloat(layer.blur / 2))
                    .offset(x: CGFloat(layer.x), y: y)))
            }
            return AnyView(view.shadow(color: color, radius: CGFloat(layer.blur / 2), x: CGFloat(layer.x), y: y))
        }
    }
}

private struct ContentShadow: ViewModifier {
    @Environment(\.appearance) private var appearance
    let layers: KeyPath<Shadows, [ShadowLayer]>
    let shown: Bool

    func body(content: Content) -> some View {
        let visible = appearance.shadows[keyPath: layers].filter { !$0.inset && !$0.isContour }
        return visible.reduce(AnyView(content)) { view, layer in
            AnyView(view.shadow(color: shown ? appearance.paint(layer.color) : Color.clear, radius: CGFloat(layer.blur / 2),
                                x: CGFloat(layer.x), y: CGFloat(layer.y)))
        }
    }
}

extension View {
    public func shadowLayers<S: InsettableShape>(_ shape: S, _ layers: KeyPath<Shadows, [ShadowLayer]> = \.floating, shown: Bool = true,
                                                 flipped: Bool = false) -> some View {
        modifier(ShadowLayers(layers: layers, shape: shape, shown: shown, flipped: flipped))
    }

    public func shadowLayers(_ layers: KeyPath<Shadows, [ShadowLayer]>, shown: Bool = true) -> some View {
        modifier(ContentShadow(layers: layers, shown: shown))
    }
}

extension View {
    public func ring<S: InsettableShape>(_ shape: S, _ color: Color?) -> some View {
        overlay(shape.strokeBorder(color ?? .clear, lineWidth: CGFloat(Tokens.Size.hairline)))
    }
}
