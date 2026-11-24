import AppKit
import Design
import SwiftUI

public struct DrawingSurface<Content: View>: View {
    @Environment(\.appearance) private var appearance
    @Binding var frame: SurfaceFrame
    let turns: Bool
    let content: (SurfaceFrame) -> Content
    @State private var size: CGSize = .zero
    @State private var pinch: (start: SurfaceFrame, anchor: CGPoint)?
    @State private var twist: (start: SurfaceFrame, anchor: CGPoint)?

    public init(frame: Binding<SurfaceFrame>, turns: Bool = true, @ViewBuilder content: @escaping (SurfaceFrame) -> Content) {
        _frame = frame
        self.turns = turns
        self.content = content
    }

    public var body: some View {
        DotWell(frame: frame, step: frame.gridStep(minimum: Tokens.Size.dotGridStep)) {
            content(frame)
        }
        .onGeometryChange(for: CGSize.self) { $0.size } action: { size = $0 }
        .eventMonitor(.scrollWheel) { sample in
            guard let local = sample.local, CGRect(origin: .zero, size: size).contains(local) else { return false }
            let event = sample.event
            if event.modifierFlags.contains(.command) {
                frame = frame.zoomed(by: exp(-Double(event.scrollingDeltaY) * Tokens.Ratio.drawingZoomStep), around: local)
            } else {
                frame = frame.moved(by: CGSize(width: event.scrollingDeltaX, height: event.scrollingDeltaY))
            }
            return true
        }
        .simultaneousGesture(MagnifyGesture()
            .onChanged { value in
                let start = pinch ?? (start: frame, anchor: CGPoint(x: value.startAnchor.x * size.width, y: value.startAnchor.y * size.height))
                pinch = start
                frame = start.start.zoomed(by: value.magnification, around: start.anchor)
            }
            .onEnded { _ in pinch = nil })
        .simultaneousGesture(RotateGesture()
            .onChanged { value in
                let start = twist ?? (start: frame, anchor: CGPoint(x: value.startAnchor.x * size.width, y: value.startAnchor.y * size.height))
                twist = start
                frame = start.start.turned(by: value.rotation.radians, around: start.anchor)
            }
            .onEnded { _ in
                if let twist { frame = frame.squared(within: Tokens.Ratio.turnCatch, around: twist.anchor) }
                twist = nil
            }, including: turns ? .all : .subviews)
    }
}

/// The well a drawing lies on: dots every step of the world, as the frame shows it.
struct DotWell<Content: View>: View {
    @Environment(\.appearance) private var appearance
    let frame: SurfaceFrame
    let step: Double
    let alignment: Alignment
    let content: Content

    init(frame: SurfaceFrame, step: Double, alignment: Alignment = .topLeading, @ViewBuilder content: () -> Content) {
        self.frame = frame
        self.step = step
        self.alignment = alignment
        self.content = content()
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: CGFloat(Tokens.Radius.row))
        ZStack(alignment: alignment) {
            shape.fill(appearance.color(\.well))
            Canvas { context, size in
                let dot = CGFloat(Tokens.Size.hairline)
                let corners = [CGPoint.zero, CGPoint(x: size.width, y: 0), CGPoint(x: 0, y: size.height), CGPoint(x: size.width, y: size.height)]
                    .map(frame.world)
                let low = CGPoint(x: corners.map(\.x).min() ?? 0, y: corners.map(\.y).min() ?? 0)
                let high = CGPoint(x: corners.map(\.x).max() ?? 0, y: corners.map(\.y).max() ?? 0)
                var dots = Path()
                var y = (low.y / step).rounded(.down) * step
                while y <= high.y {
                    var x = (low.x / step).rounded(.down) * step
                    while x <= high.x {
                        let point = frame.view(CGPoint(x: x, y: y))
                        dots.addEllipse(in: CGRect(x: point.x - dot, y: point.y - dot, width: dot * 2, height: dot * 2))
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
