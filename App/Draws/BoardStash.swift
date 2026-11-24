import AppKit
import Chrome
import Core
import Design
import Draws
import SwiftUI

/// Search the media stash and lay the chosen pictures onto the shown moodboard page.
struct BoardStash: View {
    @Environment(\.appearance) private var appearance
    let draws: DrawsState
    let close: () -> Void
    @State private var query = ""
    @State private var found: [BoardFind] = []
    @State private var chosen: [String] = []
    @State private var thumbs: [String: NSImage] = [:]

    var body: some View {
        DialogSheet(title: appearance.text("draws.board.stash"), lead: appearance.text("draws.board.stash.lead"),
                    action: appearance.text("draws.board.stash.add"), enabled: !chosen.isEmpty, tall: true, onClose: close, onAction: add) {
            InputField(text: $query, placeholder: appearance.text("draws.board.stash.search"), labelKey: "draws.board.stash.search")
                .padding(.horizontal, Raster.listInset)
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: CGFloat(Tokens.Size.mediaTileEstimate / 2)), spacing: CGFloat(Tokens.Spacing.step8))],
                          spacing: CGFloat(Tokens.Spacing.step8)) {
                    ForEach(found) { find in
                        PictureTile(image: thumbs[find.id], glyph: .board, title: Text(verbatim: find.name), meta: Text(verbatim: find.place),
                                    selected: chosen.contains(find.id))
                            .onTapGesture { toggle(find.id) }
                            .task(id: find.id) { await thumb(find) }
                    }
                }
            }
            .frame(minHeight: CGFloat(Tokens.Size.mediaTileThumbnail))
            .padding(.horizontal, Raster.listInset)
        }
        .task(id: query) {
            found = draws.findPictures(query.trimmingCharacters(in: .whitespacesAndNewlines))
        }
    }

    private func toggle(_ id: String) {
        if let index = chosen.firstIndex(of: id) { chosen.remove(at: index) } else { chosen.append(id) }
    }

    private func thumb(_ find: BoardFind) async {
        guard thumbs[find.id] == nil else { return }
        let url = find.url
        let image = await Task.detached { NSImage(contentsOf: url) }.value
        thumbs[find.id] = image
    }

    private func add() {
        let picked = chosen.compactMap { id in found.first { $0.id == id } }
        let lines = Dictionary(uniqueKeysWithValues: picked.map { ($0.url, [$0.place.components(separatedBy: "/").last ?? "", BoardCaption.title($0.name)]) })
        draws.addPictures(picked.map(\.url)) { lines[$0] ?? [] }
        close()
    }
}
