import AppKit
import Design
import Shell
import SwiftUI

public struct HeadTools<Content: View>: View {
    let content: Content

    public init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    public var body: some View {
        HStack(spacing: Raster.gap) { content }
            .environment(\.headTool, true)
    }
}
