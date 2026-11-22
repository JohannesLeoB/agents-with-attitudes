import AppKit
import Chrome
import Core
import Design
import Draws
import Shell
import SwiftUI

/// The files tab of Draws: kept works, projects, and the company templates, each opened by a click.
struct DrawsFiles: View {
    @Environment(\.appearance) private var appearance
    let draws: DrawsState
    @State private var hot: String?
    @State private var templateFiles: [URL] = []

    static let shelves = ["works", "projects", "templates"]

    var body: some View {
        OverviewGrid(groups: groups, size: .small, hot: hot, entrance: false, hover: .lift) { hot = $0 }
            .onAppear { draws.refreshWorks() }
            .task(id: draws.templatesFolder()?.path) { templateFiles = Self.files(in: draws.templatesFolder()) }
    }

    private var groups: [OverviewGroup] {
        let shown = draws.filesShelf.isEmpty ? Self.shelves : [draws.filesShelf]
        return shown.compactMap { shelf in
            let entries: [OverviewEntry]
            switch shelf {
            case "works": entries = works
            case "projects": entries = projects
            default: entries = templates
            }
            return entries.isEmpty ? nil : OverviewGroup(id: shelf, label: appearance.text("draws.files." + shelf), entries: entries)
        }
    }

    private var works: [OverviewEntry] {
        draws.works.map { work in
            let current = draws.projectID == nil && draws.draftName == work.id
            return OverviewEntry(id: "work." + work.id, mark: .icon(.sketch), headline: Text(verbatim: work.name),
                                 meta: work.modified.map { Text(verbatim: Format.day($0, locale: Format.locale(of: .main), time: true)) },
                                 highlighted: current, body: work.letters.joined(separator: " · "), preview: "", current: current,
                                 commands: [OverviewCommand(id: "finder", help: appearance.string("draws.files.finder"), icon: .folder, tone: \.inkTertiary) {
                                                if let url = draws.fileURL(of: work.id) { NSWorkspace.shared.activateFileViewerSelecting([url]) }
                                            },
                                            OverviewCommand(id: "trash", help: appearance.string("draws.files.trash"), icon: .trash, tone: \.signal) {
                                                draws.trashWork(work.id)
                                            }]) {
                draws.openWork(work.id)
            }
        }
    }

    private var projects: [OverviewEntry] {
        draws.recentProjects.map { project in
            OverviewEntry(id: "project." + project.id, mark: .icon(.folder), headline: Text(verbatim: project.title), meta: nil,
                          highlighted: draws.projectID == project.id, body: "", preview: "", current: draws.projectID == project.id) {
                draws.choose(project: project.id)
            }
        }
    }

    private var templates: [OverviewEntry] {
        let masters = draws.boardSetup.masters.map { master in
            OverviewEntry(id: "master." + master.id, mark: .icon(.board), headline: Text(verbatim: master.name),
                          meta: appearance.text("draws.board.master"), highlighted: false, body: "", preview: "", current: false) {
                draws.editor = .board
                draws.editingMaster = master.id
                draws.selection = nil
            }
        }
        let layouts = draws.packs.layouts.map { layout in
            OverviewEntry(id: "layout." + layout.id, mark: .icon(.plan), headline: appearance.text("draws.layout." + layout.id),
                          meta: appearance.text("draws.files.layout"), highlighted: false, body: "", preview: "", current: false) {
                draws.editor = .plan
                draws.choose(layout: layout.id)
            }
        }
        return masters + layouts + folderFiles
    }

    /// Files in the company templates folder and its first level of subfolders, read once per folder.
    static func files(in root: URL?) -> [URL] {
        guard let root else { return [] }
        let manager = FileManager.default
        let options: FileManager.DirectoryEnumerationOptions = [.skipsHiddenFiles]
        let top = (try? manager.contentsOfDirectory(at: root, includingPropertiesForKeys: [.isDirectoryKey], options: options)) ?? []
        let files = top.flatMap { url -> [URL] in
            guard (try? url.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true else { return [url] }
            return (try? manager.contentsOfDirectory(at: url, includingPropertiesForKeys: nil, options: options)) ?? []
        }
        return files.filter { !$0.hasDirectoryPath }.sorted { $0.path.localizedStandardCompare($1.path) == .orderedAscending }
    }

    /// The template files, each opened in its own program.
    private var folderFiles: [OverviewEntry] {
        templateFiles.map { url in
            OverviewEntry(id: "file." + url.path, mark: .icon(.doc), headline: Text(verbatim: url.deletingPathExtension().lastPathComponent),
                          meta: Text(verbatim: url.deletingLastPathComponent().lastPathComponent), highlighted: false, body: "", preview: "",
                          current: false) {
                NSWorkspace.shared.open(url)
            }
        }
    }
}

/// Left lane of the files tab: which shelf to show.
struct FilesShelves: View {
    @Environment(\.appearance) private var appearance
    let draws: DrawsState

    var body: some View {
        LaneRow(glyph: .grid, label: appearance.text("draws.files.all"), selected: draws.filesShelf.isEmpty) { draws.filesShelf = "" }
        ForEach(DrawsFiles.shelves, id: \.self) { shelf in
            LaneRow(glyph: shelf == "works" ? .sketch : shelf == "projects" ? .folder : .doc, label: appearance.text("draws.files." + shelf),
                    selected: draws.filesShelf == shelf) { draws.filesShelf = shelf }
        }
    }
}

/// Right lane of the files tab: the work open now, its name and where it lives.
struct FilesPanel: View {
    @Environment(\.appearance) private var appearance
    let draws: DrawsState
    @State private var name = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let project = draws.project {
                BlockHead(key: "draws.files.open")
                FieldRow(label: appearance.text("draws.files.project"), line: false) { Text(verbatim: project.title).designText(\.ink, Tokens.TextStyle.body) }
            } else if let work = draws.works.first(where: { $0.id == draws.draftName }) {
                BlockHead(key: "draws.files.open")
                FieldRow(label: appearance.text("draws.files.name")) {
                    ValueField(text: $name, labelKey: "draws.files.name") { draws.renameWork(work.id, to: name) }
                }
                FieldRow(label: appearance.text("draws.files.variants")) {
                    Text(verbatim: work.letters.joined(separator: " · ")).designText(\.inkSecondary, Tokens.TextStyle.body)
                }
                BlockNote(text: appearance.text("draws.files.kept"))
                    .onChange(of: work.id, initial: true) { _, id in name = id }
            }
        }
    }
}
