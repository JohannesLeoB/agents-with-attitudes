import AppKit
import SwiftUI
import WebKit

@MainActor
@Observable
final class RedoWatch {
    private(set) var possible = false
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
        let next = NSApp.keyWindow?.firstResponder?.undoManager?.canRedo == true
        if next != possible { possible = next }
    }
}
