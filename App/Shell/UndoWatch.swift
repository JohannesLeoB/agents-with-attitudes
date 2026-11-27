import AppKit
import SwiftUI

@MainActor
@Observable
final class UndoWatch {
    private(set) var undo = false
    private(set) var redo = false
    @ObservationIgnored var pane: @MainActor () -> Bool = { false }
    @ObservationIgnored private let center: NotificationCenter
    @ObservationIgnored private var observer: (any NSObjectProtocol)?

    init(center: NotificationCenter = .default) {
        self.center = center
        observer = center.addObserver(forName: NSApplication.didUpdateNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.look() }
        }
    }

    isolated deinit {
        if let observer { center.removeObserver(observer) }
    }

    private func look() {
        let manager = NSApp.keyWindow?.firstResponder?.undoManager
        let nextUndo = pane() || manager?.canUndo == true
        let nextRedo = manager?.canRedo == true
        if nextUndo != undo { undo = nextUndo }
        if nextRedo != redo { redo = nextRedo }
    }
}
