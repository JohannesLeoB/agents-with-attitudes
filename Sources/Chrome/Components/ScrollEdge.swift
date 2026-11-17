import Design
import SwiftUI

public struct ScrollEdgeKey: PreferenceKey {
    public static let defaultValue = false

    public static func reduce(value: inout Bool, nextValue: () -> Bool) {
        value = value || nextValue()
    }
}

public struct ScrollEdge: ViewModifier {
    let scrolled: Binding<Bool>?
    @State private var edge = false
    @State private var rest: Task<Void, Never>?

    public func body(content: Content) -> some View {
        content
            .onScrollGeometryChange(for: Double.self) { Double($0.contentOffset.y) } action: { _, now in
                rest?.cancel()
                guard now > 0 else {
                    mark(false)
                    return
                }
                mark(true)
                rest = Task { @MainActor in
                    try? await Task.sleep(for: .seconds(Tokens.Duration.scrollLineRest))
                    if !Task.isCancelled { mark(false) }
                }
            }
            .preference(key: ScrollEdgeKey.self, value: edge)
            .onDisappear { rest?.cancel() }
    }

    private func mark(_ on: Bool) {
        edge = on
        scrolled?.wrappedValue = on
    }
}

extension View {
    public func scrollEdge(_ scrolled: Binding<Bool>? = nil) -> some View {
        modifier(ScrollEdge(scrolled: scrolled))
    }

    public func readsScrollEdge(_ scrolled: Binding<Bool>) -> some View {
        onPreferenceChange(ScrollEdgeKey.self) { [scrolled] value in scrolled.wrappedValue = value }
    }
}
