import Design
import SwiftUI

public struct DotCanvas<Content: View>: View {
    @Environment(\.appearance) private var appearance
    let content: Content

    public init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: CGFloat(Tokens.Radius.row))
        let step = CGFloat(Tokens.Size.dotGridStep)
        let dot = CGFloat(Tokens.Size.hairline)
        ZStack {
            shape.fill(appearance.color(\.well))
            Canvas { context, size in
                var dots = Path()
                var y = step / 2
                while y < size.height {
                    var x = step / 2
                    while x < size.width {
                        dots.addEllipse(in: CGRect(x: x - dot, y: y - dot, width: dot * 2, height: dot * 2))
                        x += step
                    }
                    y += step
                }
                context.fill(dots, with: .color(appearance.color(\.lineStrong)))
            }
            .allowsHitTesting(false)
            content
        }
        .clipShape(shape)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
