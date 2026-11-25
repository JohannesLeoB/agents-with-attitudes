import Design
import SwiftUI

extension View {
    /// Turns the flag back off a moment after it was set, so a label can answer briefly ("kept", "sent") and return.
    public func momentary(_ flag: Binding<Bool>, for seconds: Double = Tokens.Duration.answer) -> some View {
        modifier(Momentary(flag: flag, seconds: seconds))
    }
}

private struct Momentary: ViewModifier {
    @Environment(\.appearance) private var appearance
    @Binding var flag: Bool
    let seconds: Double

    func body(content: Content) -> some View {
        content.task(id: flag) {
            guard flag else { return }
            try? await Task.sleep(for: .seconds(seconds))
            guard !Task.isCancelled else { return }
            withAnimation(appearance.ease(Tokens.Duration.bloom)) { flag = false }
        }
    }
}
