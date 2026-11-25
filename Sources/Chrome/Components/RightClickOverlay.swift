import AppKit
import SwiftUI

public struct RightClickOverlay: NSViewRepresentable {
    let onSecondaryClick: (NSPoint, CGPoint) -> Void

    public init(onSecondaryClick: @escaping (NSPoint) -> Void) {
        self.onSecondaryClick = { screen, _ in onSecondaryClick(screen) }
    }

    public init(local: @escaping (NSPoint, CGPoint) -> Void) {
        self.onSecondaryClick = local
    }

    public func makeNSView(context: Context) -> ClickView {
        ClickView()
    }

    public func updateNSView(_ view: ClickView, context: Context) {
        view.onSecondaryClick = onSecondaryClick
    }

    public final class ClickView: NSView {
        var onSecondaryClick: (NSPoint, CGPoint) -> Void = { _, _ in }

        override public var isFlipped: Bool { true }

        override public func hitTest(_ point: NSPoint) -> NSView? {
            guard let event = NSApp.currentEvent else { return nil }
            let secondary = event.type == .rightMouseDown || (event.type == .leftMouseDown && event.modifierFlags.contains(.control))
            return secondary ? super.hitTest(point) : nil
        }

        override public func rightMouseDown(with event: NSEvent) {
            onSecondaryClick(NSEvent.mouseLocation, convert(event.locationInWindow, from: nil))
        }

        override public func mouseDown(with event: NSEvent) {
            if event.modifierFlags.contains(.control) {
                onSecondaryClick(NSEvent.mouseLocation, convert(event.locationInWindow, from: nil))
            } else {
                super.mouseDown(with: event)
            }
        }
    }
}

extension View {
    /// Right click or control click opens these entries at the pointer; `before` runs first, e.g. to select the row. No entries, no menu.
    public func rightClickMenu(before: @escaping () -> Void = {}, _ entries: @escaping () -> [MenuEntry]) -> some View {
        modifier(RightClickMenu(before: before, entries: entries))
    }
}

private struct RightClickMenu: ViewModifier {
    @Environment(\.appearance) private var appearance
    let before: () -> Void
    let entries: () -> [MenuEntry]

    func body(content: Content) -> some View {
        content.overlay {
            RightClickOverlay { point in
                let shown = entries()
                guard !shown.isEmpty else { return }
                before()
                MenuPanel.shared.show(entries: shown, anchor: .point(point), window: NSApp.keyWindow, appearance: appearance)
            }
        }
    }
}
