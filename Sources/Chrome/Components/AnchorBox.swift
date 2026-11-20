import AppKit
import Carbon.HIToolbox
import Design
import Shell
import SwiftUI

@MainActor
public final class AnchorBox {
    weak var view: NSView?
    weak var desk: DeskState?
    var appearance = Appearance(dark: false, still: false)

    public init() {}

    public func screenRect() -> NSRect? {
        guard let view, let window = view.window else { return nil }
        return window.convertToScreen(view.convert(view.bounds, to: nil))
    }

    @discardableResult
    public func showMenu(_ entries: [MenuEntry], onClose: @escaping () -> Void = {}) -> Int? {
        guard let rect = screenRect() else { return nil }
        return MenuPanel.shared.show(entries: entries, anchor: .rect(rect), window: view?.window ?? NSApp.keyWindow, appearance: appearance, desk: desk,
                                     onClose: onClose)
    }
}

public struct AnchorMarker: NSViewRepresentable {
    let box: AnchorBox
    @Environment(\.desk) private var desk
    @Environment(\.appearance) private var appearance

    public init(box: AnchorBox) {
        self.box = box
    }

    public func makeNSView(context: Context) -> NSView {
        let view = MarkerView()
        box.view = view
        box.desk = desk
        box.appearance = appearance
        return view
    }

    public func updateNSView(_ view: NSView, context: Context) {
        box.view = view
        box.desk = desk
        box.appearance = appearance
    }
}

private final class MarkerView: NSView {
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
}
