import Design
import Shell
import SwiftUI

private struct RowPill: ViewModifier {
    func body(content: Content) -> some View {
        content
            .frame(minWidth: CGFloat(Tokens.Size.confirmPillWidth), alignment: .trailing)
            .padding(.trailing, -CGFloat(Tokens.Size.confirmPillOffset))
    }
}

extension View {
    public func rowPill() -> some View {
        modifier(RowPill())
    }
}
