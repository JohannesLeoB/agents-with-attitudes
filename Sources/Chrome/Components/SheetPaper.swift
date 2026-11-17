import Design
import SwiftUI

public struct SheetPaper<Content: View>: View {
    @Environment(\.appearance) private var appearance
    let width: Double
    let height: Double
    let margin: Double
    let stroke: Double
    let lifted: Bool
    let content: Content

    public init(width: Double, height: Double, margin: Double, stroke: Double, lifted: Bool, @ViewBuilder content: () -> Content) {
        self.width = width
        self.height = height
        self.margin = margin
        self.stroke = stroke
        self.lifted = lifted
        self.content = content()
    }

    public var body: some View {
        content
            .frame(width: CGFloat(width - margin * 2), height: CGFloat(height - margin * 2), alignment: .topLeading)
            .overlay(Rectangle().strokeBorder(appearance.color(\.sheetInk), lineWidth: CGFloat(stroke)))
            .padding(CGFloat(margin))
            .frame(width: CGFloat(width), height: CGFloat(height))
            .background(Rectangle().fill(appearance.color(\.sheet)))
            .overlay {
                if lifted { Rectangle().strokeBorder(appearance.color(\.lineStrong), lineWidth: CGFloat(Tokens.Size.hairline)) }
            }
    }
}
