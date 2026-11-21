import Design
import SwiftUI

public struct DragLayer<Load: View>: View {
    let size: CGSize
    let place: CGPoint
    let scale: CGFloat
    let fading: Bool
    let floating: Bool
    let load: Load?
    @State private var origin: CGPoint = .zero

    public init(size: CGSize, place: CGPoint, scale: CGFloat, fading: Bool, floating: Bool, load: Load?) {
        self.size = size
        self.place = place
        self.scale = scale
        self.fading = fading
        self.floating = floating
        self.load = load
    }

    public init<Model, Target>(flight: DragFlight<Model, Target>, load: (Model) -> Load) {
        self.init(size: flight.size, place: flight.place, scale: flight.scale, fading: flight.fading,
                  floating: flight.phase == .floating, load: flight.load.map(load))
    }

    public var body: some View {
        ZStack(alignment: .topLeading) {
            Color.clear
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
