import Design
import SwiftUI

public struct DropLine: View {
    @Environment(\.appearance) private var appearance
    let upright: Bool

    public init(upright: Bool) {
        self.upright = upright
    }

    public var body: some View {
        let width = CGFloat(Tokens.Size.dropLineWidth)
        Capsule()
            .fill(appearance.color(\.ink))
            .frame(width: upright ? width : nil, height: upright ? nil : width)
            .allowsHitTesting(false)
            .transition(.opacity)
    }
}
