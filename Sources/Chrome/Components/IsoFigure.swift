import Design
import SwiftUI

public enum IsoShade: Sendable {
    case top
    case side
    case front
}

public struct IsoFace: Sendable, Equatable {
    public let points: [CGPoint]
    public let shade: IsoShade

    public init(points: [CGPoint], shade: IsoShade) {
        self.points = points
        self.shade = shade
    }
}

public struct IsoFigure: View {
    @Environment(\.appearance) private var appearance
    let faces: [IsoFace]

    public init(faces: [IsoFace]) {
        self.faces = faces
    }

    public var body: some View {
        let tones: [IsoShade: Color] = [.top: appearance.color(\.ground), .side: appearance.color(\.lineStrong), .front: appearance.color(\.well)]
        let edge = appearance.color(\.inkSecondary)
        let faces = faces
        Canvas { context, size in
            let points = faces.flatMap(\.points)
            guard let left = points.map(\.x).min(), let right = points.map(\.x).max(),
                  let low = points.map(\.y).min(), let high = points.map(\.y).max(), right > left, high > low else { return }
            let stroke = CGFloat(Tokens.Size.isoFigureStroke)
            let scale = min((size.width - stroke) / (right - left), (size.height - stroke) / (high - low))
            let dx = (size.width - (right - left) * scale) / 2
            let dy = (size.height - (high - low) * scale) / 2
            for face in faces where face.points.count > 2 {
                var path = Path()
                path.addLines(face.points.map { CGPoint(x: dx + ($0.x - left) * scale, y: dy + (high - $0.y) * scale) })
                path.closeSubpath()
                context.fill(path, with: .color(tones[face.shade] ?? edge))
                context.stroke(path, with: .color(edge), style: StrokeStyle(lineWidth: stroke, lineJoin: .round))
            }
        }
        .accessibilityHidden(true)
    }
}
