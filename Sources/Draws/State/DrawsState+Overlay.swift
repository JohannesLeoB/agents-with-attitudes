import Foundation

extension DrawsState {
    /// How the newer drawing lies on the older one; what ⌘Z takes back on the light table.
    public struct OverlayLaying: Equatable, Sendable {
        public var scale: Double
        public var degrees: Double
        public var shiftX: Double
        public var shiftY: Double

        init(_ overlay: SheetOverlay) {
            scale = overlay.scale
            degrees = overlay.degrees
            shiftX = overlay.shiftX
            shiftY = overlay.shiftY
        }
    }

    /// Changes how the drawings lie on each other so it can be undone; changes under one key in a row count as one step.
    public func layOverlay(key: String? = nil, _ change: (inout SheetOverlay) -> Void) {
        guard let current = overlay else { return }
        var next = current
        change(&next)
        let before = OverlayLaying(current)
        overlay = next
        guard OverlayLaying(next) != before else { return }
        remember(key.map { "overlay." + $0 }) { state in state.restore(before) }
    }

    /// Ends a run of changes, so the next one is its own step.
    public func endEdit() {
        lastEdit = nil
    }

    private func restore(_ laying: OverlayLaying) {
        layOverlay { overlay in
            overlay.scale = laying.scale
            overlay.degrees = laying.degrees
            overlay.shiftX = laying.shiftX
            overlay.shiftY = laying.shiftY
        }
    }
}
