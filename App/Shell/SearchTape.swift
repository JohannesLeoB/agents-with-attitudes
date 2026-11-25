import Design
import SwiftUI

struct SearchTape: Shape {
    var progress: Double
    let lens: Double

    private static let lensCenter = Tokens.Glyph.searchTapeLensCenter
    private static let lensRadius = Tokens.Glyph.searchTapeLensRadius
    private static let handleStart = Tokens.Glyph.searchTapeHandleStart
    private static let handleEnd = Tokens.Glyph.searchTapeHandleEnd
    private static let handleShare = Tokens.Glyph.searchTapeHandleShare

    var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    func path(in rect: CGRect) -> Path {
        let scale = CGFloat(lens / Tokens.Size.iconBox)
        let box = CGFloat(lens)
        let left = rect.maxX - box
        let top = rect.midY - box / 2
        let radius = CGFloat(Self.lensRadius) * scale
        let done = CGFloat(min(1, max(0, progress)))
        let resting = top + CGFloat(Self.lensCenter) * scale
        let center = CGPoint(x: left + CGFloat(Self.lensCenter) * scale,
                             y: resting + (rect.maxY - radius - resting) * done)
        let floor = center.y + radius
        var path = Path()
        let handle = max(0, 1 - done / CGFloat(Self.handleShare))
        if handle > 0 {
            let start = CGPoint(x: left + CGFloat(Self.handleStart) * scale, y: top + CGFloat(Self.handleStart) * scale)
            let reach = CGFloat(Self.handleEnd - Self.handleStart) * scale * handle
            path.move(to: start)
            path.addLine(to: CGPoint(x: start.x + reach, y: start.y + reach))
        }
        if done < 1 {
            path.move(to: CGPoint(x: center.x, y: floor))
            path.addRelativeArc(center: center, radius: radius, startAngle: .radians(.pi / 2),
                                delta: .radians(2 * .pi * Double(1 - done)))
        }
        if done > 0 {
            path.move(to: CGPoint(x: center.x - (center.x - rect.minX) * done, y: floor))
            path.addLine(to: CGPoint(x: center.x + (rect.maxX - center.x) * done, y: floor))
        }
        return path
    }
}
