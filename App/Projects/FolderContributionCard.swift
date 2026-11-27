import AppKit
import Chrome
import Core
import Design
import Project
import Shell
import SwiftUI

struct FolderContributionCard: View {
    @Environment(\.appearance) private var appearance
    let projects: ProjectsState
    let contribution: FolderContribution
    let showsTree: Bool
    @Binding var preview: URL?
    @State private var trade = ""
    @State private var addingTrade = false
    @State private var dropRole: ProjectRole?
    @State private var showsMissing = false

    private var connector: String { contribution.connector }

    private var tradesPath: String? { contribution.roles[.trades] }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let recent = projects.recent[connector], !recent.isEmpty {
                BlockHead(key: "projects.recent")
                ForEach(recent) { node in
                    TreeLine(level: 0, glyph: .doc, label: Text(verbatim: node.name), meta: Text(verbatim: ProjectText.day(node.modified, locale: appearance.locale)),
                             faint: node.cloud, action: { preview = node.url }) {
                        fileActions(node)
                    }
                    .help(Text(verbatim: node.path))
                    .rightClickMenu { fileMenu(node) }
                }
                .padding(.horizontal, Raster.listInset)
            }
            if showsTree {
                BlockHead(key: "projects.tree")
                VStack(spacing: 0) {
                    ForEach(lines) { entry in
                        line(entry)
                        if addingTrade, entry.node.folder, entry.node.path == tradesPath {
                            tradeField(level: entry.level + 1)
                        }
                    }
                }
                .padding(.horizontal, Raster.listInset)
            }
            if !contribution.missing.isEmpty {
                BlockHead(key: "projects.missing")
                FieldRow(label: Text(verbatim: appearance.count("projects.missing.count", contribution.missing.count)), line: false) {
                    TextButton(label: appearance.text("projects.missing.all"), kind: .neutral) {
                        Task { await projects.add(folders: contribution.missing, connector: connector) }
                    }
                }
                Disclosure(open: showsMissing, help: appearance.string(showsMissing ? "projects.missing.hide" : "projects.missing.show")) {
                    Text(verbatim: appearance.string(showsMissing ? "projects.missing.hide" : "projects.missing.show"))
                        .designText(\.inkSecondary, Tokens.TextStyle.caption)
                } action: {
                    showsMissing.toggle()
                }
                .padding(.horizontal, Raster.markEdge)
                .frame(maxWidth: .infinity, alignment: .leading)
                if showsMissing {
                    ForEach(Array(contribution.missing.enumerated()), id: \.element) { index, path in
                        FieldRow(label: Text(verbatim: path), line: index < contribution.missing.count - 1) {
                            TextButton(label: appearance.text("projects.create"), kind: .neutral) {
                                Task { await projects.add(folder: path, connector: connector) }
                            }
                        }
                    }
                }
            }
            BlockHead(key: "projects.roles")
            BlockNote(text: appearance.text("projects.roles.note"))
            ForEach(Array(ProjectRole.allCases.enumerated()), id: \.element) { index, role in
                roleRow(role, line: index < ProjectRole.allCases.count - 1)
            }
        }
    }

    private var lines: [TreeEntry] {
        flat(projects.children[contribution.root.id] ?? [], level: 0)
    }

    private func flat(_ nodes: [ProjectNode], level: Int) -> [TreeEntry] {
        nodes.flatMap { node in
            [TreeEntry(node: node, level: level)] + (projects.expandedChildren(of: node).map { flat($0, level: level + 1) } ?? [])
        }
    }

    @ViewBuilder
    private func line(_ entry: TreeEntry) -> some View {
        let node = entry.node
        if node.folder {
            TreeLine(level: entry.level, glyph: .folder, label: Text(verbatim: node.name), open: projects.expanded.contains(node.id),
                     action: { projects.toggle(node, connector: connector) }) {
                if node.path == tradesPath {
                    small("projects.trade.add", .plus) { addingTrade = true }
                }
                small("projects.file.finder", .folder) { reveal(node.url) }
            }
            .rightClickMenu { folderMenu(node) }
        } else {
            TreeLine(level: entry.level, glyph: .doc, label: Text(verbatim: node.name), meta: Text(verbatim: meta(node)), faint: node.cloud,
                     action: { preview = node.url }) {
                fileActions(node)
            }
            .rightClickMenu { fileMenu(node) }
        }
    }

    private func fileMenu(_ node: ProjectNode) -> [MenuEntry] {
        [entry("shell.action.open", .expand) { NSWorkspace.shared.open(node.url) },
         entry("projects.file.preview", .search) { preview = node.url },
         entry("projects.file.finder", .folder) { reveal(node.url) }]
    }

    private func folderMenu(_ node: ProjectNode) -> [MenuEntry] {
        (node.path == tradesPath ? [entry("projects.trade.add", .plus) { addingTrade = true }] : [])
            + [entry("projects.file.finder", .folder) { reveal(node.url) }]
    }

    private func entry(_ key: String, _ glyph: Icon, action: @escaping () -> Void) -> MenuEntry {
        .row(MenuItem(id: key, label: appearance.text(key), glyph: glyph, action: action))
    }

    @ViewBuilder
    private func fileActions(_ node: ProjectNode) -> some View {
        small("shell.action.open", .expand) { NSWorkspace.shared.open(node.url) }
        small("projects.file.preview", .search) { preview = node.url }
        small("projects.file.finder", .folder) { reveal(node.url) }
    }

    private func small(_ key: String, _ glyph: Icon, action: @escaping () -> Void) -> some View {
        RowAction(help: appearance.string(key), glyph: glyph, action: action)
    }

    private func tradeField(level: Int) -> some View {
        let name = trade.trimmingCharacters(in: .whitespacesAndNewlines)
        return TreeField(level: level, glyph: .folder) {
            InputField(text: $trade, placeholder: appearance.text("projects.trade.prompt"), labelKey: "projects.trade.prompt")
        } trailing: {
            TextButton(label: appearance.text("projects.create"), kind: .accent, size: .compact, disabled: name.isEmpty) {
                addTrade(name)
            }
            TextButton(label: appearance.text("common.cancel"), kind: .plain, size: .compact) {
                trade = ""
                addingTrade = false
            }
        }
    }

    private func roleRow(_ role: ProjectRole, line: Bool) -> some View {
        let path = contribution.roles[role]
        return FieldRow(label: appearance.text(role.key),
                           sub: path.map { Text(verbatim: $0) } ?? appearance.text("projects.role.none"), line: line) {
            EmptyView()
        }
        .dropMark(dropRole == role && path != nil ? .onto : nil, axis: .none)
        .dropDestination(for: URL.self) { urls, _ in
            guard path != nil, !urls.isEmpty else { return false }
            Task { await projects.place(urls, as: role, connector: connector) }
            return true
        } isTargeted: { over in
            if over { dropRole = role } else if dropRole == role { dropRole = nil }
        }
    }

    private func addTrade(_ name: String) {
        guard let tradesPath, !name.isEmpty else { return }
        Task {
            guard await projects.add(folder: tradesPath + FolderSchemeEngine.separator + FolderSchemeEngine.safeName(name),
                                     connector: connector) else { return }
            trade = ""
            addingTrade = false
        }
    }

    private func meta(_ node: ProjectNode) -> String {
        let size = node.size.map { Format.bytes($0) }
        let day = ProjectText.day(node.modified, locale: appearance.locale)
        switch (size, day.isEmpty) {
        case (let size?, false): return appearance.format("projects.file.meta", size, day)
        case (let size?, true): return size
        case (nil, _): return day
        }
    }

    private func reveal(_ url: URL) {
        NSWorkspace.shared.activateFileViewerSelecting([url])
    }
}

private struct TreeEntry: Identifiable {
    let node: ProjectNode
    let level: Int

    var id: String { node.id }
}
