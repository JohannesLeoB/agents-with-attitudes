import AppKit
import SwiftUI

public struct RightClickOverlay: NSViewRepresentable {
    let onSecondaryClick: (NSPoint) -> Void

    public init(onSecondaryClick: @escaping (NSPoint) -> Void) {
        self.onSecondaryClick = onSecondaryClick
    }

    public func makeNSView(context: Context) -> ClickView {
        ClickView()
    }

    public func updateNSView(_ view: ClickView, context: Context) {
        view.onSecondaryClick = onSecondaryClick
    }

    public final class ClickView: NSView {
        var onSecondaryClick: (NSPoint) -> Void = { _ in }

        override public func hitTest(_ point: NSPoint) -> NSView? {
            guard let event = NSApp.currentEvent else { return nil }
            let secondary = event.type == .rightMouseDown || (event.type == .leftMouseDown && event.modifierFlags.contains(.control))
            return secondary ? super.hitTest(point) : nil
        }

        override public func rightMouseDown(with event: NSEvent) {
            onSecondaryClick(NSEvent.mouseLocation)
        }

        override public func mouseDown(with event: NSEvent) {
            if event.modifierFlags.contains(.control) { onSecondaryClick(NSEvent.mouseLocation) } else { super.mouseDown(with: event) }
        }
    }
}
