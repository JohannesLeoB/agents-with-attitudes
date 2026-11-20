import AppKit
import Core
import Design
import Shell
import SwiftUI

public struct RowActions<Content: View>: View {
    @Environment(\.appearance) private var appearance
    @Environment(\.rowSelected) private var selected
    let content: Content

    public init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    public var body: some View {
        HStack(spacing: CGFloat(Tokens.Spacing.step4)) { content }
            .padding(.leading, Raster.rowInset)
            .background(appearance.color(selected ? \.inverse : \.lane))
    }
}
