import AppKit
import Chrome
import Core
import Design
import Shell
import Stash
import SwiftUI

struct MediaFolderLane: View {
    let media: MediaFolderState
    let name: String
    let reconnect: (URL) -> Void
    let openSettings: () -> Void
    @Environment(\.appearance) private var appearance
    @Environment(\.desk) private var desk
    @State private var scrolled = false

    var body: some View {
        VStack(spacing: 0) {
            LaneHead(scrolled: scrolled, lane: .leading, fold: desk.map { LaneFold(desk: $0, lane: .leading, name: name, grows: false) }) {
                HeaderTitle(text: Text(verbatim: name), help: Text(verbatim: media.folder.path), menuTitle: appearance.text("stash.deck.menu")) {
                    menu
                }
            }
            ScrollView {
                LazyVStack(spacing: 0) {
                    let all = media.query.folder == nil
                    LaneRow(glyph: .gridS, label: appearance.text("stash.media.all"), selected: all, count: count(media.listing.total),
                            countTone: all ? \.onInverseSecondary : \.inkTertiary) {
                        pick(nil)
                    }
                    ForEach(MediaFolderLane.visible(media.folders, chosen: media.query.folder)) { line in
                        let selected = media.query.folder == line.path
                        LaneRow(path: Icon.folder.path, label: Text(verbatim: line.name), selected: selected, count: count(line.count),
                                countTone: selected ? \.onInverseSecondary : \.inkTertiary, level: line.level + 1) {
                            pick(line.path)
                        }
                    }
                }
                .padding(.horizontal, Raster.listInset)
                .padding(.vertical, Raster.contentTop)
            }
            .scrollIndicators(.hidden)
            .scrollEdge($scrolled)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    private var menu: [MenuEntry] {
        [
            .row(MenuItem(id: "media.reload", label: appearance.text("stash.media.menu.reload")) { media.retry() }),
            .row(MenuItem(id: "media.finder", label: appearance.text("stash.media.menu.finder")) {
                NSWorkspace.shared.open(media.root?.url ?? URL(fileURLWithPath: media.folder.path))
            }),
            .row(MenuItem(id: "media.reconnect", label: appearance.text("stash.media.reconnect")) { if let url = MediaFolderPicker.pick(appearance) { reconnect(url) } }),
            .separator(id: "media.settings.separator"),
            .row(MenuItem(id: "media.settings", label: appearance.text("stash.media.menu.settings"), action: openSettings)),
        ]
    }

    private func count(_ value: Int) -> String? {
        value > 0 ? Format.number(value) : nil
    }

    private func pick(_ folder: String?) {
        media.query.folder = folder
        desk?.unfold(.center)
    }

    static func visible(_ lines: [MediaFolderLine], chosen: String?) -> [MediaFolderLine] {
        var open: Set<String> = []
        if let chosen {
            open.insert(chosen)
            open.formUnion(MediaListEngine.ancestors(of: chosen))
        }
        return lines.filter { line in line.parent.map(open.contains) ?? true }
    }
}

struct MediaRail: View {
    let media: MediaFolderState
    let lane: LaneKind
    let height: Double
    @Environment(\.appearance) private var appearance
    @Environment(\.desk) private var desk

    var body: some View {
        LaneRail(marks: marks)
    }

    private var room: Int {
        max(1, Int((height - Tokens.Size.stripReserveTop - Tokens.Size.stripReserveBottom) / Tokens.Size.rowHeight))
    }

    private var marks: [RailMark] {
        switch lane {
        case .leading: Array(places.prefix(room))
        case .center: media.listing.shown.prefix(room).map(fileMark)
        case .trailing: media.selected.map { [fileMark($0)] } ?? []
        }
    }

    private var places: [RailMark] {
        let all = RailMark(id: "media.all", face: .icon(.gridS), help: appearance.text("stash.media.all"), selected: media.query.folder == nil) {
            media.query.folder = nil
            desk?.unfold(.center)
        }
        return [all] + media.folders.filter { $0.level == 0 }.map { line in
            RailMark(id: "media.folder." + line.path, face: .text(Initials.from(line.name)), help: Text(verbatim: line.name),
                     selected: media.query.folder == line.path) {
                media.query.folder = line.path
                desk?.unfold(.center)
            }
        }
    }

    private func fileMark(_ file: MediaFile) -> RailMark {
        RailMark(id: "media.file." + file.id, face: .icon(MediaText.glyph(file.kind)), help: Text(verbatim: file.name),
                 selected: media.selected?.id == file.id) {
            media.select(file.id)
            desk?.unfold(.trailing)
        }
    }
}

@MainActor
enum MediaFolderPicker {
    static func pick(_ appearance: Appearance) -> URL? {
        let panel = NSOpenPanel()
        panel.title = appearance.string("stash.media.pick.title")
        panel.prompt = appearance.string("stash.media.pick.prompt")
        panel.message = appearance.string("stash.media.pick.message")
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.canCreateDirectories = true
        panel.allowsMultipleSelection = false
        guard panel.runModal() == .OK else { return nil }
        return panel.url
    }
}
