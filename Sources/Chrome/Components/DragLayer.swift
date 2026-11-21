import Design
import SwiftUI

public struct DragLayer<Load: View>: View {
    let line: CGRect?
    let size: CGSize
    let place: CGPoint
    let scale: CGFloat
    let fading: Bool
    let floating: Bool
    let load: Load?
    @State private var origin: CGPoint = .zero

    public init(line: CGRect? = nil, size: CGSize, place: CGPoint, scale: CGFloat, fading: Bool, floating: Bool, load: Load?) {
        self.line = line
        self.size = size
        self.place = place
        self.scale = scale
        self.fading = fading
        self.floating = floating
        self.load = load
    }

    public init<Model, Target>(line: CGRect? = nil, flight: DragFlight<Model, Target>, load: (Model) -> Load) {
        self.init(line: line, size: flight.size, place: flight.place, scale: flight.scale, fading: flight.fading,
                  floating: flight.phase == .floating, load: flight.load.map(load))
    }

    public var body: some View {
        ZStack(alignment: .topLeading) {
            Color.clear
            if let line {
                let upright = line.height >= line.width
                let half = CGFloat(Tokens.Size.dropLineWidth) / 2
                DropLine(upright: upright)
                    .frame(width: upright ? nil : line.width, height: upright ? line.height : nil)
                    .offset(x: (upright ? line.midX - half : line.minX) - origin.x, y: (upright ? line.minY : line.midY - half) - origin.y)
            }
            if let load {
                load
                    .frame(width: size.width, height: size.height)
                    .shadowLayers(\.dragImage, shown: floating)
                    .scaleEffect(scale)
                    .opacity(fading ? 0 : 1)
                    .offset(x: place.x - origin.x, y: place.y - origin.y)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onGeometryChange(for: CGPoint.self) { $0.frame(in: .global).origin } action: { origin = $0 }
    }
}
