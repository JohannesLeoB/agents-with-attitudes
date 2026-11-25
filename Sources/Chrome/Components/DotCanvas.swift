import Design
import SwiftUI

/// A dotted well that stands still, for content that brings its own placing.
public struct DotCanvas<Content: View>: View {
    let content: Content

    public init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    public var body: some View {
        let step = Tokens.Size.dotGridStep
        DotWell(frame: SurfaceFrame(scale: 1, origin: CGPoint(x: step / 2, y: step / 2)), step: step, alignment: .center) {
            content
        }
    }
}
