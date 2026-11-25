import Design
import SwiftUI

public struct DragImage<Content: View>: View {
    @Environment(\.appearance) private var appearance
    let content: Content

    public init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: CGFloat(Tokens.Radius.card), style: .continuous)
        content
            .padding(CGFloat(Tokens.Spacing.step8))
            .frame(width: CGFloat(Tokens.Size.laneRestWidth), alignment: .leading)
            .background(appearance.color(\.lane), in: shape)
            .ring(shape, appearance.color(\.dragImageRing))
            .shadowLayers(\.dragImage)
            .padding(CGFloat(Tokens.Spacing.step12))
    }
}
