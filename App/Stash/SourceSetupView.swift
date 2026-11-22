import AppKit
import Chrome
import Core
import Design
import Stash
import SwiftUI
import UniformTypeIdentifiers

public struct SourceSetupView: View {
    public typealias Commit = @MainActor (SourceInventory, SourceTable, SourceMapping, String) throws -> SourceResult?

    private enum Origin {
        case files([URL])
        case reader(@Sendable (URL, @escaping @Sendable (SourceLoading) -> Void) async throws -> SourceInventory)
    }

    @Environment(\.appearance) private var appearance
    let title: String
    private let origin: Origin
    let commit: Commit
    let close: () -> Void
    @State private var scratch = FileManager.default.temporaryDirectory.appendingPathComponent("alfa-quelle-" + UUID().uuidString, isDirectory: true)
    @State private var inventory: SourceInventory?
    @State private var tableName = ""
    @State private var mapping: SourceMapping?
    @State private var name = ""
    @State private var problem: String?
    @State private var loading: SourceLoading?
    @State private var attempt = 0
    @State private var retry = false

    public init(title: String, load: @escaping @Sendable () async throws -> SourceInventory,
                commit: @escaping Commit, close: @escaping () -> Void) {
        self.init(title: title, origin: .reader { _, _ in try await load() }, commit: commit, close: close)
    }

    public init(title: String, urls: [URL], commit: @escaping Commit, close: @escaping () -> Void) {
        self.init(title: title, origin: .files(urls), commit: commit, close: close)
    }

    public init(shelf: DatasetShelf, urls: [URL], title: String, close: @escaping () -> Void) {
        self.init(title: title, urls: urls, commit: { try shelf.create(from: $0, table: $1, mapping: $2, name: $3) }, close: close)
    }

    public init(title: String, shelf: DatasetShelf, port: any DatasetConnectorPort, link: DatasetLink, close: @escaping () -> Void) {
        self.init(title: title, origin: .reader { scratch, progress in
                      try await DatasetShelf.load(port, link: link, scratch: scratch, progress: progress)
                  },
                  commit: { try shelf.create(from: $0, table: $1, mapping: $2, name: $3, link: link) }, close: close)
    }

    private init(title: String, origin: Origin, commit: @escaping Commit, close: @escaping () -> Void) {
        self.title = title
        self.origin = origin
        self.commit = commit
        self.close = close
    }

    @MainActor
    public static func pick(folder: String = EarthFolderStore.inbox, title: String, message: String) -> [URL]? {
        let panel = NSOpenPanel()
        panel.appearance = ForeignContent.panel
        panel.title = title
        panel.message = message
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = true
        panel.allowedContentTypes = [.zip, .commaSeparatedText, .tabSeparatedText, .json, .plainText, .folder]
        if let start = Self.earth(folder) { panel.directoryURL = start }
        return panel.runModal() == .OK ? panel.urls : nil
    }

    private static func earth(_ folder: String) -> URL? {
        let url = EarthFolderStore.room(folder)
        return FileManager.default.fileExists(atPath: url.path) ? url : nil
    }

    private var tables: [SourceTable] { inventory?.tables.filter { !$0.isRelations } ?? [] }

    private var table: SourceTable? { tables.first { $0.name == tableName } }

    public var body: some View {
        VStack(alignment: .leading, spacing: CGFloat(Tokens.Spacing.step12)) {
            VStack(alignment: .leading, spacing: CGFloat(Tokens.Spacing.step4)) {
                Text(verbatim: title).typeStyle(Tokens.TextStyle.title).foregroundStyle(appearance.color(\.ink))
                Text(verbatim: summary).typeStyle(Tokens.TextStyle.caption).foregroundStyle(appearance.color(\.inkTertiary))
            }
            if let problem {
                BlockNotice(kind: .failure, title: Text(verbatim: problem)) {
                    if retry {
                        TextButton(label: appearance.text("shell.action.retry"), kind: .neutral) {
                            self.problem = nil
                            retry = false
                            attempt += 1
                        }
                    }
                }
            } else if let inventory {
                settings(inventory)
                if let pack = mapping?.pack {
                    Text(verbatim: pack == SourceMapping.enclosed ? appearance.string("stash.source.fromEnclosed") : appearance.format("stash.source.fromPack", pack))
                        .designText(\.inkSecondary, Tokens.TextStyle.caption)
                }
                if mapping != nil { columns }
                preview
            } else {
                VStack(spacing: CGFloat(Tokens.Spacing.step8)) {
                    Spinner()
                    if let reading { Text(verbatim: reading).designText(\.inkTertiary, Tokens.TextStyle.caption) }
                }
                .frame(maxWidth: .infinity)
            }
            Spacer(minLength: 0)
            HStack(spacing: CGFloat(Tokens.Spacing.step8)) {
                Spacer(minLength: 0)
                TextButton(label: appearance.text("common.cancel"), kind: .quiet) { finish() }
                    .keyboardShortcut(.cancelAction)
                TextButton(label: appearance.text("stash.source.readNow"), kind: .accent) { importNow() }
                    .keyboardShortcut(.defaultAction)
                    .disabled(table == nil || mapping == nil)
            }
        }
        .padding(CGFloat(Tokens.Spacing.step20))
        .frame(minWidth: CGFloat(Tokens.Size.dialogWidthLarge), minHeight: CGFloat(Tokens.Size.dialogHeightLarge))
        .background(appearance.color(\.lane))
        .task(id: attempt) { await load() }
    }

    private var reading: String? {
        guard case .reader = origin else { return nil }
        switch loading {
        case .rows(let count) where count > 0: return appearance.format("stash.source.loading.rows", Format.number(count))
        case .files(let count): return appearance.count("stash.source.loading.files", count)
        default: return appearance.string("stash.source.loading")
        }
    }

    private var summary: String {
        guard let inventory else {
            guard case .files(let urls) = origin else { return "" }
            return urls.map(\.lastPathComponent).joined(separator: ", ")
        }
        var parts = [Phrase("stash.source.tables", count: inventory.tables.count), Phrase("stash.source.images", count: inventory.images.count)]
        if !inventory.documents.isEmpty { parts.append(Phrase("stash.source.documents", count: inventory.documents.count)) }
        if inventory.skipped > 0 { parts.append(Phrase("stash.source.skipped", String(inventory.skipped))) }
        if !inventory.unreadable.isEmpty { parts.append(Phrase("stash.source.unreadable", inventory.unreadable.joined(separator: ", "))) }
        if let missing = SyncSummary.unloaded(inventory.unloaded) { parts.append(missing) }
        for twin in inventory.duplicates.keys.sorted() { parts.append(Phrase("stash.source.twin", twin)) }
        return appearance.say(.joined(parts, separator: " \u{00B7} "))
    }

    @ViewBuilder
    private func settings(_ inventory: SourceInventory) -> some View {
        FieldRow(label: appearance.text("stash.source.name")) {
            ValueField(text: $name, labelKey: "stash.source.name")
        }
        if tables.count > 1 {
            FieldRow(label: appearance.text("stash.source.table")) {
                ChoiceButton(label: Text(verbatim: tableName)) {
                    tables.map { table in
                        .row(MenuItem(id: "table." + table.name, label: Text(verbatim: table.name),
                                      meta: Text(verbatim: appearance.count("stash.source.rows", table.rows.count)),
                                      checked: table.name == tableName) {
                            tableName = table.name
                            suggest()
                        })
                    }
                }
            }
        }
        if inventory.tables.contains(where: \.isRelations) {
            FieldRow(label: appearance.text("stash.source.relations")) {
                appearance.text("stash.source.relationsTaken").designText(\.inkSecondary)
            }
        }
    }

    private var columns: some View {
        ScrollView {
            VStack(spacing: 0) {
                ForEach(Array((mapping?.columns ?? []).enumerated()), id: \.element.id) { index, column in
                    SourceColumnRow(column: column) { mapping = mapping?.assigning($0, at: index) }
                }
            }
        }
        .frame(maxHeight: CGFloat(Tokens.Size.previewMaxHeight))
    }

    private var preview: some View {
        VStack(alignment: .leading, spacing: 0) {
            SectionHead(text: appearance.text("stash.source.preview"))
            ForEach(Array((table?.preview ?? []).enumerated()), id: \.offset) { _, row in
                FieldRow(label: Text(verbatim: value(.title, row) ?? "\u{2013}"), labelFit: .whole) {
                    Text(verbatim: Format.join([value(.quantity, row) ?? "", value(.group, row) ?? "", value(.place, row) ?? ""]))
                        .designText(\.inkSecondary, Tokens.TextStyle.caption)
                        .lineLimit(1)
                }
            }
        }
    }

    private func value(_ role: SourceRole, _ row: [String: String]) -> String? {
        mapping?.column(for: role).flatMap { row[$0] }
    }

    private func load() async {
        let reader: @Sendable (URL, @escaping @Sendable (SourceLoading) -> Void) async throws -> SourceInventory
        switch origin {
        case .reader(let given): reader = given
        case .files(let urls):
            reader = { scratch, _ in
                try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
                return try DatasetShelf.readSource(urls, scratch: scratch)
            }
        }
        let scratch = scratch
        loading = nil
        let (steps, report) = AsyncStream<SourceLoading>.makeStream(bufferingPolicy: .bufferingNewest(1))
        let running = Task.detached {
            defer { report.finish() }
            return try await reader(scratch) { report.yield($0) }
        }
        Task { for await step in steps { loading = step } }
        do {
            let read = try await withTaskCancellationHandler { try await running.value } onCancel: { running.cancel() }
            inventory = read
            name = read.name
            tableName = read.main?.name ?? ""
            if read.main == nil { problem = appearance.string("stash.source.noTable") }
            suggest()
        } catch {
            if Task.isCancelled { return }
            retry = true
            if case .missingFiles(let count) = error as? SourceFailure {
                problem = appearance.count("stash.source.missingFiles", count)
            } else {
                problem = appearance.format("stash.source.unreadableSource", appearance.say(Phrase(error)))
            }
        }
    }

    private func suggest() {
        guard let inventory, let table else { return }
        mapping = DatasetShelf.suggest(table, in: inventory)
    }

    private func importNow() {
        guard let inventory, let table, let mapping else { return }
        let shown = name.trimmingCharacters(in: .whitespaces).isEmpty ? inventory.name : name
        do {
            if try commit(inventory, table, mapping, shown) == nil {
                problem = appearance.string("stash.source.createFailed")
                return
            }
        } catch {
            problem = appearance.say(Phrase(error))
            return
        }
        finish()
    }

    private func finish() {
        try? FileManager.default.removeItem(at: scratch)
        close()
    }
}
