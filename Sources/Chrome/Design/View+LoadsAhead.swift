import AppKit
import Core
import Design
import Shell
import SwiftUI

extension View {
    public func loadsAhead(spacer: Double = 0, perform: @escaping () -> Void) -> some View {
        onScrollGeometryChange(for: Bool.self) { geometry in
            ListWindowEngine.remaining(content: Double(geometry.contentSize.height), offset: Double(geometry.contentOffset.y),
                                       container: Double(geometry.containerSize.height), spacer: spacer) < Tokens.Size.listLoadAhead
        } action: { was, near in
            if !was, near { perform() }
        }
    }
}
