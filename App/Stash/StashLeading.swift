import AppKit
import Combine
import Chrome
import Core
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
    @Environment(StashState.self) private var app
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
            LaneHead(scrolled: scrolled, fold: desk.map { LaneFold(desk: $0, lane: .leading, name: app.datasetName, grows: false) }) {
                HeaderTitle(text: Text(verbatim: app.datasetName), menuTitle: appearance.text("stash.deck.menu"), menu: { menu })
            }
            SidebarView(items: items, baskets: baskets, basketLines: basketLines, checkoutCount: checkouts.count, projects: projects,
                        projectLines: projectLines)
        }
        .readsScrollEdge($scrolled)
        .sheet(isPresented: $scanning) {
            ScanSheet(items: items) { scanning = false }
                .environment(app)
        }
        .sheet(isPresented: $syncing) {
            if let shelf = app.shelf {
                SyncSheet(shelf: shelf, id: app.datasetID) { syncing = false }
            }
        }
        .sheet(item: $pending) { shown in
            DialogSheet(title: appearance.text("stash.import.check"), action: appearance.text("stash.import.run"), onClose: { pending = nil },
                        onAction: {
                pending = nil
                applyImport(shown)
            }) {
                Text(verbatim: appearance.say(shown.summary.phrase))
                    .designText(\.ink)
                    .fixedSize(horizontal: false, vertical: true)
            }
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
        if hasProposals {
            rows.append(.row(MenuItem(id: "dataset.proposals", label: appearance.text("stash.dataset.proposals")) {
                runImport(directory: proposalsFolder)
            }))
        }
        rows.append(.row(MenuItem(id: "dataset.export", label: appearance.text("stash.dataset.export")) { runExport() }))
        rows.append(.row(MenuItem(id: "dataset.folder", label: appearance.text("stash.dataset.folder")) {
            NSWorkspace.shared.activateFileViewerSelecting([app.shelf?.sourceFolder(of: app.datasetID) ?? app.folder])
        }))
        return rows
    }

    private var pulling: Bool { app.shelf?.status[app.datasetID]?.isPulling ?? false }

    private func syncLabel(_ link: DatasetLink) -> String {
        if let hint = app.shelf?.status[app.datasetID]?.hint(appearance), pulling { return hint }
        return appearance.format("stash.dataset.sync", link.tableName.isEmpty ? link.kindTitle(appearance) : link.tableName)
    }

    private var proposalsFolder: URL { app.folder.appendingPathComponent(AppFolders.proposals, isDirectory: true) }

    private var hasProposals: Bool {
        let files = (try? FileManager.default.contentsOfDirectory(atPath: proposalsFolder.path)) ?? []
        return files.contains { $0.lowercased().hasSuffix(".csv") }
    }

    private func runImport(directory: URL? = nil) {
        let panel = NSOpenPanel()
        panel.appearance = ForeignContent.panel
        if let directory { panel.directoryURL = directory }
        panel.title = appearance.string("stash.import.title")
        panel.allowedContentTypes = [.commaSeparatedText, .json, .plainText, .png, .jpeg, .zip]
        panel.message = appearance.string(directory == nil ? "stash.import.message" : "stash.import.proposals")
        panel.allowsMultipleSelection = true
        guard panel.runModal() == .OK else { return }
        do {
            let keys = Set(relations.map { "\($0.positionA)|\($0.kindRaw)|\($0.positionB)" })
            let summary = try InventoryStore.preview(panel.urls, existingPositions: Set(items.map(\.position)), existingRelations: keys)
            pending = PendingImport(urls: panel.urls, summary: summary)
        } catch {
            app.fail(error, title: Phrase("stash.import.failed"))
        }
    }

    private func applyImport(_ shown: PendingImport) {
        app.trace("import.apply")
        do {
            let summary = try InventoryStore.importFiles(shown.urls, into: context, images: app.images)
            app.notify(.joined([Phrase("stash.import.done"), summary.phrase], separator: " \u{00B7} "))
        } catch {
            app.fail(error, title: Phrase("stash.import.failed"))
        }
    }

    private func runExport() {
        app.trace("export.run")
        let panel = NSOpenPanel()
        panel.appearance = ForeignContent.panel
        panel.title = appearance.string("stash.dataset.export")
        panel.prompt = appearance.string("stash.export.here")
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.canCreateDirectories = true
        guard panel.runModal() == .OK, let folder = panel.url else { return }
        do {
            let images = try InventoryStore.export(to: folder, items: items, relations: relations, projects: projects, projectLines: projectLines,
                                                   images: app.images)
            app.notify(.joined([Phrase("stash.export.summary", folder.lastPathComponent),
                                .joined([Phrase("stash.export.items", count: items.count), Phrase("stash.export.relations", count: relations.count),
                                         Phrase("stash.export.pictures", count: images)])], separator: " "))
        } catch {
            app.fail(error, title: Phrase("stash.export.failed"))
        }
    }
}
