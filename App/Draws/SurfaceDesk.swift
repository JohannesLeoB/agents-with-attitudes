import Chrome
import Design
import Draws
import Observation
import SwiftUI
import UniformTypeIdentifiers

/// Zoom and position of one drawing surface, kept while the editor is switched.
@MainActor
@Observable
final class SurfaceDesk {
    var surface = SurfaceFrame()
    var size: CGSize = .zero
    var fitted = false
    /// What the surface shows, in world units: the piece to fit, everything on it, and the scale of its own size.
    var content = CGRect.null
    var overview = CGRect.null
    var unit = 1.0

    /// Takes the measured size; the first real size fits the box.
    func measure(_ size: CGSize, fitting box: () -> CGRect) {
        self.size = size
        guard !fitted, size.width > 0 else { return }
        fitted = true
        fit(box())
    }

    func fitContent() { fit(content) }

    func fitAll() { fit(overview.isNull ? content : overview) }

    func actualSize() { actual(content, scale: unit) }

    func fit(_ box: CGRect) {
        guard size.width > 0 else { return }
        surface = surface.fitting(box, into: size, margin: Tokens.Spacing.step32)
    }

    func zoom(by factor: Double) {
        surface = surface.zoomed(by: factor, around: middle)
    }

    func turn(by delta: Double) {
        surface = surface.turned(by: delta, around: middle)
    }

    func straighten() {
        turn(by: -surface.angle)
    }

    /// The box at its own size in the middle: by default one world unit to one screen point.
    func actual(_ box: CGRect, scale: Double = 1) {
        let next = surface.zoomed(by: scale / surface.scale, around: middle)
        let shown = next.view(CGPoint(x: box.midX, y: box.midY))
        surface = next.moved(by: CGSize(width: middle.x - shown.x, height: middle.y - shown.y))
    }

    /// Shows the box in the middle at the scale on hand, when it is not fully in sight.
    func reveal(_ box: CGRect) {
        guard size.width > 0 else { return }
        let shown = surface.view(box)
        guard !CGRect(origin: .zero, size: size).contains(shown) else { return }
        surface = surface.moved(by: CGSize(width: middle.x - shown.midX, height: middle.y - shown.midY))
    }

    /// Brings the box to the middle, closer when it shows small.
    func focus(_ box: CGRect) {
        guard size.width > 0 else { return }
        let shown = surface.view(box)
        let wanted = min(size.width, size.height) / 4
        let largest = max(shown.width, shown.height, 1)
        let next = largest < wanted / 2 ? surface.zoomed(by: wanted / largest, around: middle) : surface
        let point = next.view(CGPoint(x: box.midX, y: box.midY))
        surface = next.moved(by: CGSize(width: middle.x - point.x, height: middle.y - point.y))
    }

    func visible(_ box: CGRect) -> Bool {
        guard size.width > 0 else { return true }
        return CGRect(origin: .zero, size: size).intersects(surface.view(box))
    }

    private var middle: CGPoint { CGPoint(x: size.width / 2, y: size.height / 2) }
}

/// The surfaces of the Draws editors.
@MainActor
struct DrawsSurfaces {
    let sketch = SurfaceDesk()
    let board = SurfaceDesk()
    let plan = SurfaceDesk()
    let overlay = SurfaceDesk()

    /// The surface the editor shows, if it shows one.
    func desk(_ draws: DrawsState) -> SurfaceDesk? {
        switch draws.editor {
        case .draw: sketch
        case .board: board
        case .plan: plan
        case .compare: draws.overlay == nil ? nil : overlay
        case .configurator, .render, .files: nil
        }
    }
}

extension Sketch {
    func bounds(underlay: CGRect?) -> CGRect {
        let drawn = drawnPoints.reduce(CGRect.null) { $0.union(CGRect(x: $1.x, y: $1.y, width: 0, height: 0)) }
        return underlay.map { drawn.union($0) } ?? drawn
    }
}

/// The view commands of a surface, the same in the head menu and the menu bar.
@MainActor
enum SurfaceView {
    static func entries(_ desk: SurfaceDesk, _ appearance: Appearance, pages: Bool, turns: Bool) -> [MenuEntry] {
        var entries: [MenuEntry] = [
            .row(MenuItem(id: "zoom.fit", label: appearance.text(pages ? "draws.board.zoom.page" : "draws.sketch.zoom.fit"), meta: Text(verbatim: "⌘0")) {
                desk.fitContent()
            }),
        ]
        if pages {
            entries.append(.row(MenuItem(id: "zoom.all", label: appearance.text("draws.board.zoom.all"), meta: Text(verbatim: "⌥⌘0")) { desk.fitAll() }))
        }
        entries.append(.row(MenuItem(id: "zoom.actual", label: appearance.text("draws.board.zoom.actual"), meta: Text(verbatim: "⌘1")) { desk.actualSize() }))
        guard turns else { return entries }
        return entries + [.separator(id: "turn.line"),
                          .row(MenuItem(id: "turn.quarter", label: appearance.text("draws.view.turn")) { desk.turn(by: .pi / 2) }),
                          .row(MenuItem(id: "turn.reset", label: appearance.text("draws.view.straighten")) { desk.straighten() })]
    }
}

/// Whether a file is one of the given kinds, by its name.
enum FileKind {
    static func of(_ url: URL, _ kinds: [UTType]) -> Bool {
        guard let type = UTType(filenameExtension: url.pathExtension) else { return false }
        return kinds.contains(where: type.conforms)
    }
}
