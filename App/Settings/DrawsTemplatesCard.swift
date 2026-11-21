import AppKit
import Chrome
import Core
import Hub
import SwiftUI

struct DrawsTemplatesCard: View {
    @Environment(\.appearance) private var appearance
    let state: SettingsState
    @State private var shelves: [(name: String, count: Int)] = []

    var body: some View {
        VStack(spacing: 0) {
            BlockNote(text: appearance.text("settings.drawsTemplates.note"))
            FieldRow(label: appearance.text("settings.drawsTemplates.folder"),
                     sub: state.drawsTemplates.isEmpty ? nil : Text(verbatim: (state.drawsTemplates as NSString).abbreviatingWithTildeInPath),
                     subFit: .middle) {
                TextButton(label: appearance.text("settings.drawsTemplates.choose"), size: .compact) { choose() }
            }
            if state.drawsTemplates.isEmpty {
                FieldRow(label: appearance.text("settings.drawsTemplates.none"), line: false) { EmptyView() }
            }
            ForEach(Array(shelves.enumerated()), id: \.offset) { index, shelf in
                FieldRow(label: Text(verbatim: shelf.name), line: index < shelves.count - 1) {
                    ValueText(text: Text(verbatim: appearance.format("settings.drawsTemplates.count", Format.number(shelf.count))), tone: \.inkSecondary)
                }
            }
        }
        .task(id: state.drawsTemplates) { shelves = await Self.shelves(in: state.drawsTemplates) }
    }

    private func choose() {
        let panel = NSOpenPanel()
        panel.appearance = ForeignContent.panel
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        if !state.drawsTemplates.isEmpty { panel.directoryURL = URL(fileURLWithPath: state.drawsTemplates, isDirectory: true) }
        guard panel.runModal() == .OK, let url = panel.url else { return }
        state.setDrawsTemplates(url.standardizedFileURL.path)
    }

    private static func shelves(in path: String) async -> [(name: String, count: Int)] {
        guard !path.isEmpty else { return [] }
        return await Task.detached {
            let manager = FileManager.default
            let root = URL(fileURLWithPath: path, isDirectory: true)
            let entries = (try? manager.contentsOfDirectory(at: root, includingPropertiesForKeys: [.isDirectoryKey], options: [.skipsHiddenFiles])) ?? []
            let loose = entries.filter { (try? $0.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) != true }
            let folders = entries.filter { (try? $0.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true }
            let counted = folders.map { folder in
                let files = manager.enumerator(at: folder, includingPropertiesForKeys: [.isDirectoryKey], options: [.skipsHiddenFiles])?
                    .compactMap { $0 as? URL }.filter { (try? $0.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) != true }.count ?? 0
                return (name: folder.lastPathComponent, count: files)
            }.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
            return (loose.isEmpty ? [] : [(name: root.lastPathComponent, count: loose.count)]) + counted
        }.value
    }
}
