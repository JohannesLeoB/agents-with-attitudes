import AppKit
import Design
import SwiftUI

public struct DrawingSurface<Content: View>: View {
    @Environment(\.appearance) private var appearance
    @Binding var frame: SurfaceFrame
    let content: (SurfaceFrame) -> Content
    @State private var size: CGSize = .zero
    @State private var pinch: (start: SurfaceFrame, anchor: CGPoint)?

    public init(frame: Binding<SurfaceFrame>, @ViewBuilder content: @escaping (SurfaceFrame) -> Content) {
        _frame = frame
        self.content = content
    }

    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: CGFloat(Tokens.Radius.row))
        ZStack(alignment: .topLeading) {
            shape.fill(appearance.color(\.well))
            Canvas { context, size in
                let step = frame.gridStep(minimum: Tokens.Size.dotGridStep)
                let dot = CGFloat(Tokens.Size.hairline)
                let corner = frame.world(.zero)
                let far = frame.world(CGPoint(x: size.width, y: size.height))
                var dots = Path()
                var y = (corner.y / step).rounded(.down) * step
                while y <= far.y {
                    var x = (corner.x / step).rounded(.down) * step
                    while x <= far.x {
                        let point = frame.view(CGPoint(x: x, y: y))
                        dots.addEllipse(in: CGRect(x: point.x - dot, y: point.y - dot, width: dot * 2, height: dot * 2))
                        x += step
                    }
                    y += step
                }
                context.fill(dots, with: .color(appearance.color(\.lineStrong)))
            }
            .allowsHitTesting(false)
            content(frame)
        }
        .clipShape(shape)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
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
    }
}
