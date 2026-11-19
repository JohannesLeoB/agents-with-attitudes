import AppKit
import Chrome
import Core
import Design
import Stash
import SwiftUI
import UniformTypeIdentifiers

public struct SourceSetupView: View {
    public typealias Commit = @MainActor (SourceInventory, SourceTable, SourceMapping, String) -> SourceResult?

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

    public init(shelf: DatasetShelf, urls: [URL], close: @escaping () -> Void) {
        self.init(title: "Neuer Datensatz aus Quelle", urls: urls,
                  commit: { shelf.create(from: $0, table: $1, mapping: $2, name: $3) }, close: close)
    }

    public init(title: String, shelf: DatasetShelf, port: any DatasetConnectorPort, link: DatasetLink, close: @escaping () -> Void) {
        self.init(title: title, origin: .reader { scratch, progress in
                      try await DatasetShelf.load(port, link: link, scratch: scratch, progress: progress)
                  },
                  commit: { shelf.create(from: $0, table: $1, mapping: $2, name: $3, link: link) }, close: close)
    }

    private init(title: String, origin: Origin, commit: @escaping Commit, close: @escaping () -> Void) {
        self.title = title
        self.origin = origin
        self.commit = commit
        self.close = close
    }

    @MainActor
    public static func pick(folder: String = EarthFolderStore.inbox, title: String = "Neuer Datensatz aus Quelle") -> [URL]? {
        let panel = NSOpenPanel()
        panel.title = title
        panel.message = "ZIP, Ordner, CSV oder JSON wählen"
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
        VStack(alignment: .leading, spacing: Tokens.Spacing.step16) {
            head
            if let problem {
                Text(problem).foregroundStyle(appearance.color(\.inkSecondary))
                if retry {
                    Button("Erneut versuchen") {
                        self.problem = nil
                        retry = false
                        attempt += 1
                    }
                }
            } else if let inventory {
                settings(inventory)
                if let pack = mapping?.pack {
                    Text(pack == "Beipackzettel" ? "Zuordnung aus dem Beipackzettel der Quelle" : "Zuordnung aus Pack „\(pack)“").foregroundStyle(appearance.color(\.inkSecondary))
                }
                if mapping != nil { columns }
                preview
            } else {
                VStack(spacing: Tokens.Spacing.step8) {
                    ProgressView()
                    if let reading { Text(reading).foregroundStyle(appearance.color(\.inkTertiary)) }
                }
                .frame(maxWidth: .infinity)
            }
            Spacer(minLength: 0)
            HStack {
                Spacer()
                Button("Abbrechen") { finish() }
                    .keyboardShortcut(.cancelAction)
                Button("Einlesen") { importNow() }
                    .keyboardShortcut(.defaultAction)
                    .disabled(table == nil || mapping == nil)
            }
        }
        .font(.face(Tokens.TextSize.body))
        .foregroundStyle(appearance.color(\.ink))
        .padding(Tokens.Spacing.step20)
        .frame(minWidth: CGFloat(Tokens.Size.sheetSetupWidth), minHeight: CGFloat(Tokens.Size.sheetSetupHeight))
        .task(id: attempt) { await load() }
    }

    private var head: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.step4) {
            Text(title).font(.face(Tokens.TextSize.title, weight: Tokens.Weight.medium))
            Text(summary).foregroundStyle(appearance.color(\.inkTertiary))
        }
    }

    private var reading: String? {
        guard case .reader = origin else { return nil }
        switch loading {
        case .rows(let count) where count > 0: return appearance.format("stash.source.loading.rows", StashText.grouped(count))
        case .files(let count): return appearance.format("stash.source.loading.files", StashText.grouped(count))
        default: return appearance.string("stash.source.loading")
        }
    }

    private var summary: String {
        guard let inventory else {
            guard case .files(let urls) = origin else { return "" }
            return urls.map(\.lastPathComponent).joined(separator: ", ")
        }
        var parts = ["\(inventory.tables.count) Tabellen", "\(inventory.images.count) Bilder"]
        if !inventory.documents.isEmpty { parts.append("\(inventory.documents.count) PDFs") }
        if inventory.skipped > 0 { parts.append("\(inventory.skipped) übersprungen") }
        if !inventory.unreadable.isEmpty { parts.append("unlesbar: " + inventory.unreadable.joined(separator: ", ")) }
        if let missing = SyncSummary.unloadedText(inventory.unloaded, appearance) { parts.append(missing) }
        for twin in inventory.duplicates.keys.sorted() {
            parts.append("\(twin) ist dieselbe Tabelle")
        }
        return parts.joined(separator: " · ")
    }

    private func settings(_ inventory: SourceInventory) -> some View {
        Grid(alignment: .leading, horizontalSpacing: Tokens.Spacing.step12, verticalSpacing: Tokens.Spacing.step8) {
            GridRow {
                Text("Name").foregroundStyle(appearance.color(\.inkTertiary))
                TextField("Name des Datensatzes", text: $name).textFieldStyle(.roundedBorder).frame(maxWidth: CGFloat(Tokens.Size.fieldMaxWidth))
            }
            if tables.count > 1 {
                GridRow {
                    Text("Tabelle").foregroundStyle(appearance.color(\.inkTertiary))
                    Picker("", selection: $tableName) {
                        ForEach(tables) { table in Text("\(table.name) · \(table.rows.count) Zeilen").tag(table.name) }
                    }
                    .labelsHidden()
                    .frame(maxWidth: CGFloat(Tokens.Size.fieldMaxWidth))
                    .onChange(of: tableName) { suggest() }
                }
            }
            if inventory.tables.contains(where: \.isRelations) {
                GridRow {
                    Text("Beziehungen").foregroundStyle(appearance.color(\.inkTertiary))
                    Text("werden mit übernommen").foregroundStyle(appearance.color(\.inkSecondary))
                }
            }
        }
    }

    private var columns: some View {
        ScrollView {
            VStack(spacing: 0) {
                ForEach(Array((mapping?.columns ?? []).enumerated()), id: \.element.id) { index, column in
                    HStack(alignment: .top, spacing: Tokens.Spacing.step12) {
                        Circle()
                            .strokeBorder(appearance.color(\.inkTertiary), lineWidth: 1)
                            .background(Circle().fill(column.certainty == .sure ? appearance.color(\.ink) : (column.certainty == .likely ? appearance.color(\.inkTertiary) : Color.clear)))
                            .frame(width: CGFloat(Tokens.Spacing.statusDot), height: CGFloat(Tokens.Spacing.statusDot))
                            .padding(.top, CGFloat(Tokens.Spacing.step6))
                            .help(certaintyText(column.certainty))
                        VStack(alignment: .leading, spacing: 2) {
                            Text(column.name).fontWeight(.medium)
                            Text(column.samples.joined(separator: " · ")).foregroundStyle(appearance.color(\.inkTertiary)).lineLimit(1)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        Picker("", selection: role(index)) {
                            ForEach(SourceRoleGroup.allCases) { group in
                                Section {
                                    ForEach(group.roles) { role in Text(role.label).tag(role) }
                                } header: {
                                    appearance.text(group.key)
                                }
                            }
                        }
                        .labelsHidden()
                        .frame(width: CGFloat(Tokens.Size.columnLabel))
                    }
                    .padding(.vertical, Tokens.Spacing.step8)
                    Divider()
                }
            }
        }
        .frame(maxHeight: CGFloat(Tokens.Size.previewMaxHeight))
    }

    private var preview: some View {
        VStack(alignment: .leading, spacing: Tokens.Spacing.step4) {
            Text("Vorschau").foregroundStyle(appearance.color(\.inkTertiary))
            ForEach(Array((table?.rows.prefix(Tokens.Count.previewRows) ?? []).enumerated()), id: \.offset) { _, row in
                HStack(spacing: Tokens.Spacing.step12) {
                    Text(value(.title, row) ?? "–").lineLimit(1).frame(maxWidth: .infinity, alignment: .leading)
                    Text(value(.quantity, row) ?? "").frame(width: CGFloat(Tokens.Size.columnNumber), alignment: .trailing)
                    Text(value(.group, row) ?? "").lineLimit(1).frame(width: CGFloat(Tokens.Size.columnName), alignment: .leading)
                    Text(value(.place, row) ?? "").lineLimit(1).frame(width: CGFloat(Tokens.Size.columnName), alignment: .leading)
                }
                .foregroundStyle(appearance.color(\.inkSecondary))
            }
        }
    }

    private func value(_ role: SourceRole, _ row: [String: String]) -> String? {
        mapping?.column(for: role).flatMap { row[$0] }
    }

    private func certaintyText(_ certainty: SourceCertainty) -> String {
        switch certainty {
        case .sure: "sicher erkannt"
        case .likely: "wahrscheinlich"
        case .guess: "geraten, bitte prüfen"
        }
    }

    private func role(_ index: Int) -> Binding<SourceRole> {
        Binding(
            get: { mapping?.columns[index].role ?? .extra },
            set: { role in
                guard var current = mapping else { return }
                if role.once, let other = current.columns.firstIndex(where: { $0.role == role }), other != index {
                    current.columns[other].role = .extra
                }
                current.columns[index].role = role
                current.columns[index].certainty = .sure
                mapping = current
            }
        )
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
            if read.main == nil { problem = "In dieser Quelle steckt keine lesbare Tabelle (CSV, TSV oder JSON)." }
            suggest()
        } catch {
            if Task.isCancelled { return }
            retry = true
            if case .missingFiles(let count) = error as? SourceFailure {
                problem = (count == 1 ? "1 Anhang kam" : "\(count) Anhänge kamen") + " nicht an. Erneut versuchen lädt nur, was noch fehlt."
            } else {
                problem = "Die Quelle lässt sich nicht lesen: \(error.localizedDescription)"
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
        if commit(inventory, table, mapping, shown) == nil {
            problem = "Der neue Datensatz ließ sich nicht anlegen."
            return
        }
        finish()
    }

    private func finish() {
        try? FileManager.default.removeItem(at: scratch)
        close()
    }
}
