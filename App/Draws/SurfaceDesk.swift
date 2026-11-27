import Chrome
import Design
import Draws
import Observation
import SwiftUI
import UniformTypeIdentifiers

@MainActor
@Observable
final class SurfaceDesk {
    var surface = SurfaceFrame()
    var size: CGSize = .zero
    var fitted = false
    var content = CGRect.null
    var overview = CGRect.null
    var unit = 1.0
    var kept: DrawsPlace.Pose?
    var resumed = false

    init(kept: DrawsPlace.Pose? = nil) {
        self.kept = kept
    }

    func measure(_ size: CGSize, fitting box: () -> CGRect) {
        self.size = size
        guard !fitted, size.width > 0 else { return }
        fitted = true
        if let kept {
            self.kept = nil
            resumed = true
            resume(kept)
        } else {
            fit(box())
        }
    }

    var pose: DrawsPlace.Pose? {
        guard fitted, size.width > 0 else { return nil }
        let center = surface.world(middle)
        return DrawsPlace.Pose(scale: surface.scale, angle: surface.angle, x: center.x, y: center.y)
    }

    private func resume(_ pose: DrawsPlace.Pose) {
        let next = SurfaceFrame(scale: pose.scale, angle: pose.angle)
        let shown = next.view(CGPoint(x: pose.x, y: pose.y))
        surface = next.moved(by: CGSize(width: middle.x - shown.x, height: middle.y - shown.y))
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

    func actual(_ box: CGRect, scale: Double = 1) {
        let next = surface.zoomed(by: scale / surface.scale, around: middle)
        let shown = next.view(CGPoint(x: box.midX, y: box.midY))
        surface = next.moved(by: CGSize(width: middle.x - shown.x, height: middle.y - shown.y))
    }

    func reveal(_ box: CGRect) {
        guard size.width > 0 else { return }
        let shown = surface.view(box)
        guard !CGRect(origin: .zero, size: size).contains(shown) else { return }
        surface = surface.moved(by: CGSize(width: middle.x - shown.midX, height: middle.y - shown.midY))
    }

    func focus(_ box: CGRect) {
        guard size.width > 0 else { return }
        let shown = surface.view(box)
        let wanted = min(size.width, size.height) * Tokens.Ratio.focusShare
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

@MainActor
struct DrawsSurfaces {
    let sketch: SurfaceDesk
    let board: SurfaceDesk
    let plan: SurfaceDesk
    let overlay: SurfaceDesk

    init(kept: [String: DrawsPlace.Pose] = [:]) {
        sketch = SurfaceDesk(kept: kept[EditorKind.draw.rawValue])
        board = SurfaceDesk(kept: kept[EditorKind.board.rawValue])
        plan = SurfaceDesk(kept: kept[EditorKind.plan.rawValue])
        overlay = SurfaceDesk(kept: kept[EditorKind.compare.rawValue])
    }

    func poses(over kept: [String: DrawsPlace.Pose]) -> [String: DrawsPlace.Pose] {
        let desks = [(EditorKind.draw, sketch), (.board, board), (.plan, plan), (.compare, overlay)]
        return desks.reduce(into: kept) { poses, entry in
            if let pose = entry.1.pose { poses[entry.0.rawValue] = pose }
        }
    }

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

enum FileKind {
    static func of(_ url: URL, _ kinds: [UTType]) -> Bool {
        guard let type = UTType(filenameExtension: url.pathExtension) else { return false }
        return kinds.contains(where: type.conforms)
    }
}
