import Chrome
import Core
import Design
import Stash
import SwiftUI

struct AirtablePickSheet: View {
    @Environment(\.appearance) private var appearance
    let shelf: DatasetShelf
    let ports: [AirtableDatasetAdapter]
    let openConnections: () -> Void
    let close: () -> Void
    @State private var connectorID: String
    @State private var spaces: [SourceChoice] = []
    @State private var spaceID = ""
    @State private var loadedSpace: String?
    @State private var sheets: [SourceSheet] = []
    @State private var tableID: String?
    @State private var viewID: String?
    @State private var cadence = CadenceChoice.manual
    @State private var loadingSpaces = false
    @State private var spacesRead = false
    @State private var loadingSheets = false
    @State private var sheetRequest = 0
    @State private var failure: SourceFailure?
    @State private var chosen: ChosenTable?

    private struct ChosenTable {
        let port: AirtableDatasetAdapter
        let link: DatasetLink
    }

    init(shelf: DatasetShelf, ports: [AirtableDatasetAdapter], openConnections: @escaping () -> Void, close: @escaping () -> Void) {
        self.shelf = shelf
        self.ports = ports
        self.openConnections = openConnections
        self.close = close
        _connectorID = State(initialValue: ports.first?.connector ?? "")
    }

    @MainActor
    static func ports(_ shelf: DatasetShelf) -> [AirtableDatasetAdapter] {
        (shelf.sourcePorts?() ?? []).compactMap { $0 as? AirtableDatasetAdapter }
    }

    private var port: AirtableDatasetAdapter? { ports.first { $0.connector == connectorID } }

    private var space: String { spaceID.trimmingCharacters(in: .whitespaces) }

    private var sheet: SourceSheet? { sheets.first { $0.id == tableID } }

    private var loading: Bool { loadingSpaces || loadingSheets }

    private var baseMissing: Bool { spacesRead && !loading && spaces.isEmpty && space.isEmpty && failure == nil }

    private var showsWayToConnections: Bool {
        if baseMissing { return true }
        switch failure {
        case .notConnected, .denied, .scopeMissing, .notFound: return true
        default: return false
        }
    }

    var body: some View {
        if let chosen {
            SourceSetupView(title: appearance.format("stash.source.title.named", appearance.string(chosen.port.titleKey)),
                            shelf: shelf, port: chosen.port, link: chosen.link, close: close)
        } else if ports.isEmpty {
            page {
                BlockNotice(kind: .warning, title: appearance.text("stash.airtable.noConnection.title"),
                            text: appearance.text("stash.airtable.noConnection.text"))
            } actions: {
                TextButton(label: appearance.text("text.common.cancel"), kind: .plain, action: close)
                TextButton(label: appearance.text("stash.airtable.toConnections"), kind: .accent, action: openConnections)
            }
        } else {
            form
        }
    }

    private func page<Content: View, Actions: View>(@ViewBuilder _ content: () -> Content,
                                                    @ViewBuilder actions: () -> Actions) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            appearance.text("stash.airtable.title")
                .typeStyle(Tokens.TextStyle.title)
                .foregroundStyle(appearance.color(\.ink))
                .padding(.horizontal, CGFloat(Tokens.Spacing.step16))
                .padding(.bottom, CGFloat(Tokens.Spacing.step12))
            content()
            HStack(spacing: CGFloat(Tokens.Spacing.step12)) {
                Spacer(minLength: 0)
                actions()
            }
            .padding(.horizontal, CGFloat(Tokens.Spacing.step16))
            .padding(.top, CGFloat(Tokens.Spacing.step12))
        }
        .padding(.vertical, CGFloat(Tokens.Spacing.step20))
        .frame(minWidth: CGFloat(Tokens.Size.laneRestWidth) * 2, alignment: .topLeading)
        .background(appearance.color(\.lane))
    }

    private var form: some View {
        page {
            if ports.count > 1, let port {
                FieldRow(label: appearance.text("stash.airtable.connector")) {
                    ChoiceButton(label: appearance.text(port.titleKey)) {
                        ports.map { option in
                            .row(MenuItem(id: option.connector, label: appearance.text(option.titleKey), check: check(option.connector == connectorID)) {
                                connectorID = option.connector
                            })
                        }
                    }
                }
            }
            if !spaces.isEmpty {
                FieldRow(label: appearance.text("stash.airtable.space")) {
                    ChoiceButton(label: spaceLabel) {
                        spaces.map { option in
                            .row(MenuItem(id: option.id, label: Text(verbatim: option.name), meta: Text(verbatim: option.id),
                                          check: check(option.id == space)) {
                                spaceID = option.id
                                Task { await loadSheets() }
                            })
                        }
                    }
                }
            }
            FieldRow(label: appearance.text("stash.airtable.space.id"), sub: appearance.text("stash.airtable.space.id.sub")) {
                ValueField(text: $spaceID, labelKey: "stash.airtable.space.id", prompt: Text(verbatim: "app\u{2026}"), fit: .middle) {
                    Task { await loadSheets() }
                }
            }
            if !sheets.isEmpty {
                FieldRow(label: appearance.text("stash.airtable.table")) {
                    ChoiceButton(label: sheet.map { Text(verbatim: $0.name) } ?? appearance.text("stash.airtable.table.pick")) {
                        sheets.map { option in
                            .row(MenuItem(id: option.id, label: Text(verbatim: option.name),
                                          meta: Text(verbatim: appearance.format("stash.airtable.table.fields", String(option.fieldCount))),
                                          check: check(option.id == tableID)) {
                                tableID = option.id
                                viewID = nil
                            })
                        }
                    }
                }
            }
            if let sheet, !sheet.views.isEmpty {
                FieldRow(label: appearance.text("stash.airtable.view")) {
                    ChoiceButton(label: sheet.views.first { $0.id == viewID }.map { Text(verbatim: $0.name) } ?? appearance.text("stash.airtable.view.all")) {
                        [.row(MenuItem(id: "view.all", label: appearance.text("stash.airtable.view.all"), check: check(viewID == nil)) { viewID = nil })]
                            + sheet.views.map { option in
                                .row(MenuItem(id: option.id, label: Text(verbatim: option.name), check: check(option.id == viewID)) {
                                    viewID = option.id
                                })
                            }
                    }
                }
            }
            FieldRow(label: appearance.text("stash.airtable.cadence"), line: false) {
                ChoiceButton(label: appearance.text(cadence.key)) {
                    DatasetLink.choices.map { option in
                        .row(MenuItem(id: option.rawValue, label: appearance.text(option.key), check: check(option == cadence)) {
                            cadence = option
                        })
                    }
                }
            }
            notice
        } actions: {
            if showsWayToConnections {
                TextButton(label: appearance.text("stash.airtable.toConnections"), kind: .neutral, action: openConnections)
            }
            TextButton(label: appearance.text("text.common.cancel"), kind: .plain, action: close)
            TextButton(label: appearance.text("stash.airtable.next"), kind: .accent, disabled: sheet == nil || space != loadedSpace) { proceed() }
        }
        .task(id: connectorID) { await loadSpaces() }
    }

    private var spaceLabel: Text {
        if let name = spaces.first(where: { $0.id == space })?.name { return Text(verbatim: name) }
        return appearance.text("stash.airtable.space.pick")
    }

    @ViewBuilder
    private var notice: some View {
        if loading {
            BlockNote(text: appearance.text("stash.airtable.loading"))
        } else if let failure {
            BlockNotice(kind: .failure, title: Text(verbatim: appearance.format(failure.key, arguments: failure.arguments)))
        } else if baseMissing {
            BlockNotice(kind: .warning, title: appearance.text("stash.airtable.noBase.title"), text: appearance.text("stash.airtable.noBase.text"))
        } else {
            BlockNote(text: appearance.text("stash.airtable.readOnly"))
        }
    }

    private func check(_ on: Bool) -> Text? {
        on ? appearance.text(SettingsKeys.menuCheck) : nil
    }

    private func loadSpaces() async {
        guard let port else { return }
        sheetRequest += 1
        spaces = []
        sheets = []
        tableID = nil
        viewID = nil
        loadedSpace = nil
        failure = nil
        spacesRead = false
        spaceID = port.preset()
        loadingSheets = false
        loadingSpaces = true
        let found: [SourceChoice]?
        let refused: SourceFailure?
        do {
            found = try await port.spaces()
            refused = nil
        } catch {
            found = nil
            refused = AirtableDatasetAdapter.failure(error)
        }
        guard !Task.isCancelled else { return }
        spaces = found ?? []
        failure = refused
        loadingSpaces = false
        spacesRead = true
        if !space.isEmpty { await loadSheets() }
    }

    private func loadSheets() async {
        guard let port, !space.isEmpty, space != loadedSpace else { return }
        let requested = space
        sheetRequest += 1
        let mine = sheetRequest
        loadedSpace = requested
        sheets = []
        tableID = nil
        viewID = nil
        failure = nil
        loadingSheets = true
        do {
            let found = try await port.sheets(in: requested)
            guard mine == sheetRequest else { return }
            sheets = found
            if found.count == 1 { tableID = found.first?.id }
        } catch {
            guard mine == sheetRequest else { return }
            loadedSpace = nil
            failure = AirtableDatasetAdapter.failure(error)
        }
        loadingSheets = false
    }

    private func proceed() {
        guard let port, let sheet, let loadedSpace else { return }
        let link = DatasetLink(kind: port.kind, connector: port.connector, space: loadedSpace,
                               spaceName: spaces.first { $0.id == loadedSpace }?.name ?? "",
                               table: sheet.id, tableName: sheet.name, view: viewID, cadence: cadence.cadence)
        chosen = ChosenTable(port: port, link: link)
    }
}
