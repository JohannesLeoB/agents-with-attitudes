import Chrome
import Design
import Stash
import SwiftData
import SwiftUI
import UniformTypeIdentifiers

struct DragSpot: ViewModifier {
    let target: DragTarget?
    @Environment(StashState.self) private var app

    func body(content: Content) -> some View {
        if let target {
            content
                .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { app.stage.targets[target] = $0 }
                .onDisappear { app.stage.targets[target] = nil }
                .dropMark(target.drop != nil && app.stage.choice == .target(target) ? .onto : nil, axis: .none)
        } else {
            content
        }
    }
}
