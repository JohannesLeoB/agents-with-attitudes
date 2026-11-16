import AppKit
import SwiftUI
import UniformTypeIdentifiers

public struct SourceSetupView: View {
    let shelf: StashShelf
    let urls: [URL]
    let close: () -> Void
    @State private var scratch = FileManager.default.temporaryDirectory.appendingPathComponent("alfa-quelle-" + UUID().uuidString, isDirectory: true)
    @State private var inventory: SourceInventory?
    @State private var tableName = ""
    @State private var mapping: SourceMapping?
    @State private var name = ""
    @State private var problem: String?

    public init(shelf: StashShelf, urls: [URL], close: @escaping () -> Void) {
        self.shelf = shelf
        self.urls = urls
        self.close = close
    }

    @MainActor
    public static func pick() -> [URL]? {
        let panel = NSOpenPanel()
        panel.title = "Neuer Datensatz aus Quelle"
        panel.message = "ZIP, Ordner, CSV oder JSON wählen"
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = true
        panel.allowedContentTypes = [.zip, .commaSeparatedText, .tabSeparatedText, .json, .plainText, .folder]
        if let inbox = Self.inbox { panel.directoryURL = inbox }
        return panel.runModal() == .OK ? panel.urls : nil
    }

    private static var inbox: URL? {
        let url = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("alfa_earth/Eingang", isDirectory: true)
        return FileManager.default.fileExists(atPath: url.path) ? url : nil
    }

    private var tables: [SourceTable] { inventory?.tables.filter { !$0.isRelations } ?? [] }

    private var table: SourceTable? { tables.first { $0.name == tableName } }

    public var body: some View {
        VStack(alignment: .leading, spacing: Tok.Space.step16) {
            head
            if let problem {
                Text(problem).foregroundStyle(Tok.C.ink2)
            } else if let inventory {
                settings(inventory)
                if let pack = mapping?.pack {
                    Text(pack == "Beipackzettel" ? "Zuordnung aus dem Beipackzettel der Quelle" : "Zuordnung aus Pack „\(pack)“").foregroundStyle(Tok.C.ink2)
                }
                if mapping != nil { columns }
                preview
            } else {
                ProgressView().frame(maxWidth: .infinity)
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
        .font(.alfaBody)
        .foregroundStyle(Tok.C.ink)
        .padding(Tok.Space.step20)
        .frame(minWidth: 820, minHeight: 640)
        .task { await load() }
    }

    private var head: some View {
        VStack(alignment: .leading, spacing: Tok.Space.step4) {
            Text("Neuer Datensatz aus Quelle").font(.alfa(18, weight: Tok.Weight.medium))
            Text(summary).foregroundStyle(Tok.C.ink3)
        }
    }

    private var summary: String {
        guard let inventory else { return urls.map(\.lastPathComponent).joined(separator: ", ") }
        var parts = ["\(inventory.tables.count) Tabellen", "\(inventory.images.count) Bilder"]
        if !inventory.documents.isEmpty { parts.append("\(inventory.documents.count) PDFs") }
        if inventory.skipped > 0 { parts.append("\(inventory.skipped) übersprungen") }
        if !inventory.unreadable.isEmpty { parts.append("unlesbar: " + inventory.unreadable.joined(separator: ", ")) }
        for twin in inventory.duplicates.keys.sorted() {
            parts.append("\(twin) ist dieselbe Tabelle")
        }
        return parts.joined(separator: " · ")
    }

    private func settings(_ inventory: SourceInventory) -> some View {
        Grid(alignment: .leading, horizontalSpacing: Tok.Space.step12, verticalSpacing: Tok.Space.step8) {
            GridRow {
                Text("Name").foregroundStyle(Tok.C.ink3)
                TextField("Name des Datensatzes", text: $name).textFieldStyle(.roundedBorder).frame(maxWidth: 320)
            }
            if tables.count > 1 {
                GridRow {
                    Text("Tabelle").foregroundStyle(Tok.C.ink3)
                    Picker("", selection: $tableName) {
                        ForEach(tables) { table in Text("\(table.name) · \(table.rows.count) Zeilen").tag(table.name) }
                    }
                    .labelsHidden()
                    .frame(maxWidth: 320)
                    .onChange(of: tableName) { suggest() }
                }
            }
            if inventory.tables.contains(where: \.isRelations) {
                GridRow {
                    Text("Beziehungen").foregroundStyle(Tok.C.ink3)
                    Text("werden mit übernommen").foregroundStyle(Tok.C.ink2)
                }
            }
        }
    }

    private var columns: some View {
        ScrollView {
            VStack(spacing: 0) {
                ForEach(Array((mapping?.columns ?? []).enumerated()), id: \.element.id) { index, column in
                    HStack(alignment: .top, spacing: Tok.Space.step12) {
                        Circle()
                            .strokeBorder(Tok.C.ink3, lineWidth: 1)
                            .background(Circle().fill(column.certainty == .sure ? Tok.C.ink : (column.certainty == .likely ? Tok.C.ink3 : Color.clear)))
                            .frame(width: 8, height: 8)
                            .padding(.top, 6)
                            .help(certaintyText(column.certainty))
                        VStack(alignment: .leading, spacing: 2) {
                            Text(column.name).fontWeight(.medium)
                            Text(column.samples.joined(separator: " · ")).foregroundStyle(Tok.C.ink3).lineLimit(1)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        Picker("", selection: role(index)) {
                            ForEach(SourceRole.allCases) { role in Text(role.label).tag(role) }
                        }
                        .labelsHidden()
                        .frame(width: 200)
                    }
                    .padding(.vertical, Tok.Space.step8)
                    Divider()
                }
            }
        }
        .frame(maxHeight: 300)
    }

    private var preview: some View {
        VStack(alignment: .leading, spacing: Tok.Space.step4) {
            Text("Vorschau").foregroundStyle(Tok.C.ink3)
            ForEach(Array((table?.rows.prefix(5) ?? []).enumerated()), id: \.offset) { _, row in
                HStack(spacing: Tok.Space.step12) {
                    Text(value(.title, row) ?? "–").lineLimit(1).frame(maxWidth: .infinity, alignment: .leading)
                    Text(value(.quantity, row) ?? "").frame(width: 70, alignment: .trailing)
                    Text(value(.group, row) ?? "").lineLimit(1).frame(width: 140, alignment: .leading)
                    Text(value(.place, row) ?? "").lineLimit(1).frame(width: 120, alignment: .leading)
                }
                .foregroundStyle(Tok.C.ink2)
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
        let urls = urls, scratch = scratch
        do {
            let read = try await Task.detached {
                try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
                return try StashShelf.readSource(urls, scratch: scratch)
            }.value
            inventory = read
            name = read.name
            tableName = read.main?.name ?? ""
            if read.main == nil { problem = "In dieser Quelle steckt keine lesbare Tabelle (CSV, TSV oder JSON)." }
            suggest()
        } catch {
            problem = "Die Quelle lässt sich nicht lesen: \(error.localizedDescription)"
        }
    }

    private func suggest() {
        guard let inventory, let table else { return }
        mapping = StashShelf.suggest(table, in: inventory)
    }

    private func importNow() {
        guard let inventory, let table, let mapping else { return }
        let shown = name.trimmingCharacters(in: .whitespaces).isEmpty ? inventory.name : name
        if shelf.create(from: inventory, table: table, mapping: mapping, name: shown) == nil {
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
