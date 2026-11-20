import Chrome
import Design
import Stash
import SwiftData
import SwiftUI
import UniformTypeIdentifiers

struct ItemDropTarget: ViewModifier {
    var accepts = true
    var springLoaded: (() -> Void)?
    let onDrop: ([Int]) -> Bool

    @State private var targeted = false
    @State private var loadTask: Task<Void, Never>?

    func body(content: Content) -> some View {
        content
            .dropDestination(for: ItemDragPayload.self) { payloads, _ in
                loadTask?.cancel()
                guard accepts else { return false }
                let positions = payloads.filter(\.isValid).flatMap(\.positions)
                return positions.isEmpty ? false : onDrop(positions)
            } isTargeted: { inside in
                targeted = inside
                loadTask?.cancel()
                guard inside, let springLoaded else { return }
                loadTask = Task {
                    try? await Task.sleep(for: .seconds(Tokens.Duration.springLoad))
                    guard !Task.isCancelled else { return }
                    await MainActor.run { springLoaded() }
                }
            }
            .dropMark(targeted && accepts ? .onto : nil, axis: .none)
    }
}
