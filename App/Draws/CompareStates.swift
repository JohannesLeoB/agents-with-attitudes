import AppKit
import Chrome
import Core
import Design
import Draws
import SwiftUI
import UniformTypeIdentifiers

/// Left lane of the comparison: the drawings in the folder of the older state, oldest first.
/// A click lays a drawing on as the newer state; the menu makes it the base instead.
struct CompareStates: View {
    @Environment(\.appearance) private var appearance
    let draws: DrawsState

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let overlay = draws.overlay {
                SectionHead(text: appearance.text("draws.overlay.states"))
                ForEach(Self.drawings(near: overlay.older), id: \.self) { url in
                    let role = url == overlay.older ? "draws.overlay.base" : url == overlay.newer ? "draws.overlay.against" : nil
                    LaneRow(glyph: .doc, label: Text(verbatim: url.deletingPathExtension().lastPathComponent),
                            selected: role != nil, count: role.map(appearance.string), menu: {
                                [.row(MenuItem(id: "state.base", label: appearance.text("draws.overlay.as.base")) { lay(older: url) }),
                                 .row(MenuItem(id: "state.against", label: appearance.text("draws.overlay.as.against")) { lay(newer: url) })]
                            }) {
                        lay(newer: url)
                    }
                }
            } else {
                BlockNote(text: appearance.text("draws.overlay.states.none"))
            }
        }
    }

    private func lay(newer url: URL) {
        guard let overlay = draws.overlay, url != overlay.older, url != overlay.newer else { return }
        draws.overlay = SheetOverlay(older: overlay.older, newer: url)
    }

    private func lay(older url: URL) {
        guard let overlay = draws.overlay, url != overlay.older else { return }
        draws.overlay = SheetOverlay(older: url, newer: url == overlay.newer ? overlay.older : overlay.newer)
    }

    /// PDFs and pictures beside the given drawing, ordered by name so dated names run oldest first.
    static func drawings(near url: URL) -> [URL] {
        let folder = url.deletingLastPathComponent()
        let found = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles])) ?? []
        let drawings = found.filter { file in
            guard let type = UTType(filenameExtension: file.pathExtension) else { return false }
            return OverlaySheet.types.contains(where: type.conforms)
        }
        return drawings.sorted { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending }
    }
}
