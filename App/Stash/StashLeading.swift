import AppKit
import Chrome
import Design
import Shell
import Stash
import SwiftData
import SwiftUI
import UniformTypeIdentifiers

struct StashLeading: View {
    @Environment(\.appearance) private var appearance
    @Environment(\.desk) private var desk
    @Environment(\.modelContext) private var context
    @Environment(AppState.self) private var app
    @Query(sort: \Item.position) private var items: [Item]
    @Query private var relations: [Relation]
    @Query(sort: \Basket.created) private var baskets: [Basket]
    @Query private var basketLines: [BasketLine]
    @Query private var checkouts: [Checkout]
    @Query(sort: \Project.created) private var projects: [Project]
    @Query private var projectLines: [ProjectLine]
    @State private var pending: PendingImport?
    @State private var scanning = false
    @State private var syncing = false
    @State private var scrolled = false

    private struct PendingImport: Identifiable {
        let id = UUID()
        let urls: [URL]
        let summary: InventoryStore.ImportSummary
    }

    var body: some View {
        VStack(spacing: 0) {
            LaneHead(scrolled: scrolled, lane: .leading, fold: StashFold.lane(desk, .leading, app.datasetName, grows: false)) {
                HeaderTitle(text: Text(verbatim: app.datasetName), menuTitle: appearance.text("stash.deck.menu"), menu: { menu })
            }
            SidebarView(items: items, baskets: baskets, basketLines: basketLines, checkoutCount: checkouts.count, projects: projects,
                        projectLines: projectLines)
        }
        .readsScrollEdge($scrolled)
        .onChange(of: items.count, initial: true) { app.review = SignalEngine.review(in: context) }
        .onReceive(NotificationCenter.default.publisher(for: ModelContext.didSave)) { _ in app.review = SignalEngine.review(in: context) }
        .sheet(isPresented: $scanning) {
            ScanSheet(items: items) { scanning = false }
                .environment(app)
        }
        .sheet(isPresented: $syncing) {
            if let shelf = app.shelf {
                SyncSheet(shelf: shelf, id: app.datasetID) { syncing = false }
            }
        }
        .confirmationDialog("Import prüfen", isPresented: Binding(get: { pending != nil }, set: { if !$0 { pending = nil } }),
                            presenting: pending) { shown in
            Button("Importieren") { applyImport(shown) }
        } message: { shown in
            Text(shown.summary.text)
        }
    }

    private var menu: [MenuEntry] {
        var rows: [MenuEntry] = [.row(MenuItem(id: "dataset.scan", label: appearance.text("stash.dataset.scan")) { scanning = true })]
        if let shelf = app.shelf, shelf.isMirrored(app.datasetID) {
            rows.append(.row(MenuItem(id: "dataset.reload", label: appearance.text("stash.dataset.reload")) { shelf.rebuild(app.datasetID) }))
        } else if let link = app.link, app.shelf != nil {
            rows.append(.row(MenuItem(id: "dataset.sync", label: Text(verbatim: syncLabel(link))) { syncing = true }))
        }
        rows.append(.separator(id: "dataset.files"))
        rows.append(.row(MenuItem(id: "dataset.import", label: appearance.text("stash.dataset.import")) { runImport() }))
        if app.proposals && hasProposals {
            rows.append(.row(MenuItem(id: "dataset.proposals", label: appearance.text("stash.dataset.proposals")) {
                runImport(directory: AppPaths.proposalsDir)
            }))
        }
        rows.append(.row(MenuItem(id: "dataset.export", label: appearance.text("stash.dataset.export")) { runExport() }))
        rows.append(.row(MenuItem(id: "dataset.folder", label: appearance.text("stash.dataset.folder")) {
            NSWorkspace.shared.activateFileViewerSelecting([app.shelf?.sourceFolder(of: app.datasetID) ?? app.folder ?? AppPaths.supportDir])
        }))
        return rows
    }

    private var pulling: Bool { app.shelf?.status[app.datasetID]?.isPulling ?? false }

    private func syncLabel(_ link: DatasetLink) -> String {
        if let hint = app.shelf?.status[app.datasetID]?.hint(appearance), pulling { return hint }
        return appearance.format("stash.dataset.sync", link.tableName.isEmpty ? link.kindTitle : link.tableName)
    }

    private var hasProposals: Bool {
        let files = (try? FileManager.default.contentsOfDirectory(atPath: AppPaths.proposalsDir.path)) ?? []
        return files.contains { $0.lowercased().hasSuffix(".csv") }
    }

    private func runImport(directory: URL? = nil) {
        let panel = NSOpenPanel()
        if let directory { panel.directoryURL = directory }
        panel.title = "Daten importieren"
        panel.allowedContentTypes = [.commaSeparatedText, .json, .plainText, .png, .jpeg, .zip]
        panel.message = directory == nil ? "CSV, JSON, Bilder oder ZIP wählen" : "Vorschläge des Beraters"
        panel.allowsMultipleSelection = true
        guard panel.runModal() == .OK else { return }
        do {
            let keys = Set(relations.map { "\($0.positionA)|\($0.kindRaw)|\($0.positionB)" })
            let summary = try InventoryStore.preview(panel.urls, existingPositions: Set(items.map(\.position)), existingRelations: keys)
            pending = PendingImport(urls: panel.urls, summary: summary)
        } catch {
            app.fail(error, title: "Import fehlgeschlagen")
        }
    }

    private func applyImport(_ shown: PendingImport) {
        app.trace("import.apply")
        do {
            let summary = try InventoryStore.importFiles(shown.urls, into: context)
            app.alert = AlertMessage(title: "Import abgeschlossen", text: summary.text)
        } catch {
            app.fail(error, title: "Import fehlgeschlagen")
        }
    }

    private func runExport() {
        app.trace("export.run")
        let panel = NSOpenPanel()
        panel.title = "Daten exportieren"
        panel.prompt = "Hier exportieren"
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.canCreateDirectories = true
        guard panel.runModal() == .OK, let folder = panel.url else { return }
        do {
            let images = try InventoryStore.export(to: folder, items: items, relations: relations, projects: projects, projectLines: projectLines, includeImages: true)
            app.alert = AlertMessage(title: "Export abgeschlossen",
                                     text: "\(items.count) Artikel, \(relations.count) Beziehungen und \(images) Bilder wurden nach „\(folder.lastPathComponent)“ geschrieben.")
        } catch {
            app.fail(error, title: "Export fehlgeschlagen")
        }
    }
}
