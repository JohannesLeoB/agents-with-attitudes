import Foundation

extension DrawsState {
    public var place: DrawsPlace {
        DrawsPlace(project: projectID, work: draftName, variant: currentID, editor: editor.rawValue, boardPage: boardPage,
                   overlay: overlay.map { laid in
                       DrawsPlace.Laid(older: laid.older.path, newer: laid.newer.path, olderPage: laid.olderPage, newerPage: laid.newerPage,
                                       scale: laid.scale, degrees: laid.degrees, shiftX: laid.shiftX, shiftY: laid.shiftY,
                                       look: laid.look.rawValue, curtain: laid.curtain)
                   })
    }

    /// Opens Draws where the user left it; a project not yet known opens once the folders have been read.
    public func resume(_ place: DrawsPlace) {
        wantedVariant = place.variant
        if let id = place.project {
            if projects.project(id) != nil { choose(project: id) } else { wantedProject = id }
        } else if !place.work.isEmpty, place.work != draftName, listWorks().contains(where: { $0.id == place.work }) {
            draftName = place.work
            load()
        } else if let wanted = place.variant, variants.contains(where: { $0.id == wanted }) {
            select(wanted)
            wantedVariant = nil
        }
        editor = EditorKind(rawValue: place.editor) ?? editor
        boardPage = place.boardPage
        overlay = place.overlay.flatMap(Self.laid)
    }

    private static func laid(_ place: DrawsPlace.Laid) -> SheetOverlay? {
        let older = URL(fileURLWithPath: place.older), newer = URL(fileURLWithPath: place.newer)
        guard FileManager.default.fileExists(atPath: older.path), FileManager.default.fileExists(atPath: newer.path) else { return nil }
        var overlay = SheetOverlay(older: older, newer: newer)
        overlay.olderPage = place.olderPage
        overlay.newerPage = place.newerPage
        overlay.scale = place.scale
        overlay.degrees = place.degrees
        overlay.shiftX = place.shiftX
        overlay.shiftY = place.shiftY
        overlay.look = SheetOverlay.Look(rawValue: place.look) ?? .tracing
        overlay.curtain = place.curtain
        return overlay
    }
}
