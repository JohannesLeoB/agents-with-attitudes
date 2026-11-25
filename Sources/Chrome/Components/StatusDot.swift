import Design
import SwiftUI

public struct StatusDot: View {
    let fill: Color?
    let ring: Color?

    public init(fill: Color?, ring: Color? = nil) {
        self.fill = fill
        self.ring = ring
    }

    public var body: some View {
        let side = CGFloat(Tokens.Size.statusDot)
        ZStack {
            if let fill { Circle().fill(fill) }
            if let ring { Circle().strokeBorder(ring, lineWidth: CGFloat(Tokens.Size.hairline)) }
        }
        .frame(width: side, height: side)
    }
}
