import Chrome
import SwiftUI

struct SearchTape: Shape {
    var progress: Double
    let lens: Double

    var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    func path(in rect: CGRect) -> Path {
        let scale = CGFloat(lens / SheetValues.iconBox)
        let box = CGFloat(lens)
        let left = rect.maxX - box
        let top = rect.midY - box / 2
        let radius = CGFloat(SheetValues.lensRadius) * scale
        let done = CGFloat(min(1, max(0, progress)))
        let resting = top + CGFloat(SheetValues.lensCenter) * scale
        let center = CGPoint(x: left + CGFloat(SheetValues.lensCenter) * scale,
                             y: resting + (rect.maxY - radius - resting) * done)
        let floor = center.y + radius
        var path = Path()
        let handle = max(0, 1 - done / CGFloat(SheetValues.lensHandleShare))
        if handle > 0 {
            let start = CGPoint(x: left + CGFloat(SheetValues.lensHandleStart) * scale, y: top + CGFloat(SheetValues.lensHandleStart) * scale)
            let reach = CGFloat(SheetValues.lensHandleEnd - SheetValues.lensHandleStart) * scale * handle
            path.move(to: start)
            path.addLine(to: CGPoint(x: start.x + reach, y: start.y + reach))
        }
        if done < 1 {
            path.move(to: CGPoint(x: center.x, y: floor))
            path.addRelativeArc(center: center, radius: radius, startAngle: .degrees(SheetValues.lensUnrollStart),
                                delta: .degrees(SheetValues.fullTurn * Double(1 - done)))
        }
        if done > 0 {
            path.move(to: CGPoint(x: center.x - (center.x - rect.minX) * done, y: floor))
            path.addLine(to: CGPoint(x: center.x + (rect.maxX - center.x) * done, y: floor))
        }
        return path
    }
}
