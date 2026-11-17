import AppKit
import Chrome
import Core
import Design
import Shell
import Stash
import SwiftData
import SwiftUI

struct ReorderView: View {
    let items: [Item]
    let projects: [Project]
    let projectLines: [ProjectLine]

    @Environment(\.appearance) private var appearance
    @Environment(\.desk) private var desk
    @Environment(AppState.self) private var app
    @State private var scrolled = false

    private var lines: [ReorderLine] {
        ReorderEngine.lines(items: items, projectShortages: ProjectEngine.shortages(items: items, projects: projects, lines: projectLines))
    }

    var body: some View {
        let shown = lines
        let title = appearance.string("stash.reorder.title")
        VStack(spacing: 0) {
            LaneHead(scrolled: scrolled, lane: .center, fold: StashFold.lane(desk, .center, title)) {
                HeaderTitle(text: Text(verbatim: title), count: shown.isEmpty ? nil : Format.number(shown.count))
            } actions: {
                if !shown.isEmpty {
                    SymbolButton(help: appearance.string("stash.reorder.copy"), glyph: .doc, customPath: StashGlyph.path("doc.on.doc")) { copy() }
                    SymbolButton(help: appearance.string("stash.reorder.save"), glyph: .save) { save() }
                }
            }
            if shown.isEmpty {
                ContentPlaceholder(kind: .empty, text: appearance.text("stash.reorder.empty"), glyph: { Glyph(.check) }, action: { EmptyView() })
            } else {
                ScrollView {
                    LazyVStack(spacing: 0) { ForEach(shown, id: \.position) { row($0) } }
                        .padding(.horizontal, Raster.listInset)
                        .padding(.vertical, Raster.contentTop)
                }
                .scrollEdge($scrolled)
            }
        }
    }

    private func row(_ line: ReorderLine) -> some View {
        let selected = app.selectedPosition == line.position
        let link = URL(string: line.link).flatMap { $0.scheme?.lowercased() == "https" ? $0 : nil }
        return LaneRow(path: StashGlyph.path("cart"), label: Text(verbatim: "#\(line.position) \(line.name)"), selected: selected,
                       count: StashText.join([StashText.grouped(line.suggested), line.unit], separator: " "),
                       countTone: selected ? \.onInverseSecondary : \.ink, action: { app.select(line.position) }) {
            if let link {
                SymbolButton(help: appearance.string("stash.reorder.link"), glyph: .link, side: Tokens.Size.chipHeight) {
                    NSWorkspace.shared.open(link)
                }
            }
        }
        .help(Text(verbatim: appearance.format("stash.reorder.help", StashText.grouped(line.quantity), ReorderEngine.reasonText(line.reason))))
    }

    private func copy() {
        app.trace("reorder.copy")
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(ReorderEngine.fileContent(lines), forType: .string)
        app.notify("Nachbestellliste kopiert")
    }

    private func save() {
        app.trace("reorder.save")
        let panel = NSSavePanel()
        panel.title = "Nachbestellliste speichern"
        panel.nameFieldStringValue = "nachbestellung.csv"
        panel.allowedContentTypes = [.commaSeparatedText]
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try ReorderEngine.csv(lines).write(to: url)
            app.notify("Gespeichert: \(url.lastPathComponent)")
        } catch {
            app.fail(error, title: "Speichern fehlgeschlagen")
        }
    }
}
