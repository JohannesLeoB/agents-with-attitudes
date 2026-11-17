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

    private var connector: String { contribution.inlet }

    private var tradesPath: String? { contribution.roles[.trades] }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            BlockHead(key: "projects.connector.folder")
            SettingsRow(label: Text(verbatim: contribution.root.name)) {
                TextButton(label: appearance.text("projects.file.finder"), kind: .neutral) { reveal(contribution.root.url) }
            }
            if let recent = projects.recent[connector], !recent.isEmpty {
                BlockHead(key: "projects.recent")
                ForEach(recent) { node in
                    TreeLine(level: 0, glyph: .doc, label: Text(verbatim: node.name), meta: Text(verbatim: when(node.modified)),
                             faint: node.cloud, action: { preview = node.url }) {
                        fileActions(node)
                    }
                    .help(Text(verbatim: node.path))
                }
                .padding(.horizontal, CGFloat(Tokens.Spacing.step8))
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
                .padding(.horizontal, CGFloat(Tokens.Spacing.step8))
            }
            if !contribution.missing.isEmpty {
                BlockHead(key: "projects.missing")
                ForEach(Array(contribution.missing.enumerated()), id: \.element) { index, path in
                    SettingsRow(label: Text(verbatim: path), line: index < contribution.missing.count - 1) {
                        TextButton(label: appearance.text("projects.missing.create"), kind: .neutral) {
                            Task { await projects.add(folder: path, connector: connector) }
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
        } else {
            TreeLine(level: entry.level, glyph: .doc, label: Text(verbatim: node.name), meta: Text(verbatim: meta(node)), faint: node.cloud,
                     action: { preview = node.url }) {
                fileActions(node)
            }
        }
    }

    @ViewBuilder
    private func fileActions(_ node: ProjectNode) -> some View {
        small("projects.file.open", .expand) { NSWorkspace.shared.open(node.url) }
        small("projects.file.preview", .search) { preview = node.url }
        small("projects.file.finder", .folder) { reveal(node.url) }
    }

    private func small(_ key: String, _ glyph: Icon, action: @escaping () -> Void) -> some View {
        SymbolButton(help: appearance.string(key), glyph: glyph, side: Tokens.Spacing.step24, ringed: false, hover: .fill, action: action)
    }

    private func tradeField(level: Int) -> some View {
        let name = trade.trimmingCharacters(in: .whitespacesAndNewlines)
        return HStack(spacing: CGFloat(Tokens.Spacing.step8)) {
            Color.clear.frame(width: CGFloat(Tokens.Size.treeIndent * Double(level) + Tokens.Spacing.step12), height: 0)
            InputField(text: $trade, placeholder: appearance.text("projects.trade.prompt"), labelKey: "projects.trade.prompt")
            TextButton(label: appearance.text("projects.trade.create"), kind: .accent, size: .compact, disabled: name.isEmpty) {
                addTrade(name)
            }
            TextButton(label: appearance.text("text.common.cancel"), kind: .plain, size: .compact) {
                trade = ""
                addingTrade = false
            }
        }
        .padding(.horizontal, CGFloat(Tokens.Spacing.step8))
        .padding(.vertical, CGFloat(Tokens.Spacing.step4))
    }

    private func roleRow(_ role: ProjectRole, line: Bool) -> some View {
        let path = contribution.roles[role]
        return SettingsRow(label: appearance.text(role.key),
                           sub: path.map { Text(verbatim: $0) } ?? appearance.text("projects.role.none"), line: line) {
            EmptyView()
        }
        .dropDestination(for: URL.self) { urls, _ in
            guard path != nil, !urls.isEmpty else { return false }
            Task { await projects.place(urls, as: role, connector: connector) }
            return true
        }
    }

    private func addTrade(_ name: String) {
        guard let tradesPath, !name.isEmpty else { return }
        let clean = name.components(separatedBy: CharacterSet(charactersIn: FolderSchemeEngine.separator)).joined(separator: " ")
        Task {
            guard await projects.add(folder: tradesPath + FolderSchemeEngine.separator + clean, connector: connector) else { return }
            trade = ""
            addingTrade = false
        }
    }

    private func meta(_ node: ProjectNode) -> String {
        let size = node.size.map { Format.bytes($0) }
        switch (size, node.modified) {
        case (let size?, _?): return appearance.format("projects.file.meta", size, when(node.modified))
        case (let size?, nil): return size
        case (nil, _?): return when(node.modified)
        case (nil, nil): return ""
        }
    }

    private func when(_ date: Date?) -> String {
        date.map { $0.formatted(.dateTime.day().month(.abbreviated).year().locale(appearance.locale)) } ?? ""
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
