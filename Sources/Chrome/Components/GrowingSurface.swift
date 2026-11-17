import Design
import SwiftUI

public struct GrowingSurface: Shape {
    var progress: Double
    let start: CGRect
    let radius: Double

    public init(progress: Double, start: CGRect, radius: Double = Tokens.Radius.blob) {
        self.progress = progress
        self.start = start
        self.radius = radius
    }

    public var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    public func path(in rect: CGRect) -> Path {
        let share = CGFloat(min(1, max(0, progress)))
        func blend(_ from: CGFloat, _ to: CGFloat) -> CGFloat { from + (to - from) * share }
        let frame = CGRect(x: blend(start.minX, rect.minX), y: blend(start.minY, rect.minY),
                           width: blend(start.width, rect.width), height: blend(start.height, rect.height))
        return Path(roundedRect: frame, cornerRadius: CGFloat(radius) * (1 - share), style: .continuous)
    }
}
