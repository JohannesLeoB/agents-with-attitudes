import Chrome
import Design
import Stash
import SwiftUI

struct AirtablePickSheet: View {
    @Environment(\.appearance) private var appearance
    let shelf: StashShelf
    let ports: [AirtableDatasetAdapter]
    let close: () -> Void
    @State private var inletID: String
    @State private var spaces: [SourceChoice] = []
    @State private var spaceID = ""
    @State private var loadedSpace: String?
    @State private var sheets: [SourceSheet] = []
    @State private var tableID: String?
    @State private var viewID: String?
    @State private var cadence = DatasetCadence.manual
    @State private var loadingSpaces = false
    @State private var loadingSheets = false
    @State private var sheetRequest = 0
    @State private var problem: String?
    @State private var chosen: DatasetLink?

    init(shelf: StashShelf, ports: [AirtableDatasetAdapter], close: @escaping () -> Void) {
        self.shelf = shelf
        self.ports = ports
        self.close = close
        _inletID = State(initialValue: ports.first?.inlet ?? "")
    }

    @MainActor
    static func ports(_ shelf: StashShelf) -> [AirtableDatasetAdapter] {
        (shelf.sourcePorts?() ?? []).compactMap { $0 as? AirtableDatasetAdapter }
    }

    private var port: AirtableDatasetAdapter? { ports.first { $0.inlet == inletID } ?? ports.first }

    private var space: String { spaceID.trimmingCharacters(in: .whitespaces) }

    private var sheet: SourceSheet? { sheets.first { $0.id == tableID } }

    private var loading: Bool { loadingSpaces || loadingSheets }

    var body: some View {
        if let chosen, let port {
            SourceSetupView(shelf: shelf, port: port, link: chosen, close: close)
        } else {
            form
        }
    }

    private var form: some View {
        VStack(alignment: .leading, spacing: 0) {
            appearance.text("stash.airtable.title")
                .typeStyle(Tokens.TextStyle.title)
                .foregroundStyle(appearance.color(\.ink))
                .padding(.horizontal, CGFloat(Tokens.Spacing.step16))
                .padding(.bottom, CGFloat(Tokens.Spacing.step12))
            if ports.count > 1, let port {
                SettingsRow(label: appearance.text("stash.airtable.inlet")) {
                    ChoiceButton(label: Text(verbatim: port.title)) {
                        ports.map { option in
                            .row(MenuItem(id: option.inlet, label: Text(verbatim: option.title), check: check(option.inlet == inletID)) {
                                inletID = option.inlet
                            })
                        }
                    }
                }
            }
            if !spaces.isEmpty {
                SettingsRow(label: appearance.text("stash.airtable.space")) {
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
            SettingsRow(label: appearance.text("stash.airtable.space.id"), sub: appearance.text("stash.airtable.space.id.sub")) {
                ValueField(text: $spaceID, labelKey: "stash.airtable.space.id", prompt: Text(verbatim: "app\u{2026}")) {
                    Task { await loadSheets() }
                }
            }
            if !sheets.isEmpty {
                SettingsRow(label: appearance.text("stash.airtable.table")) {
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
                SettingsRow(label: appearance.text("stash.airtable.view")) {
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
            SettingsRow(label: appearance.text("stash.airtable.cadence"), line: false) {
                ChoiceButton(label: appearance.text(cadence.key)) {
                    DatasetCadence.allCases.map { option in
                        .row(MenuItem(id: option.rawValue, label: appearance.text(option.key), check: check(option == cadence)) {
                            cadence = option
                        })
                    }
                }
            }
            BlockNote(text: notice)
            HStack(spacing: CGFloat(Tokens.Spacing.step12)) {
                Spacer(minLength: 0)
                TextButton(label: appearance.text("text.common.cancel"), kind: .plain, action: close)
                TextButton(label: appearance.text("stash.airtable.next"), kind: .accent, disabled: sheet == nil || loading || space != loadedSpace) { proceed() }
            }
            .padding(.horizontal, CGFloat(Tokens.Spacing.step16))
            .padding(.top, CGFloat(Tokens.Spacing.step12))
        }
        .padding(.vertical, CGFloat(Tokens.Spacing.step20))
        .frame(minWidth: CGFloat(Tokens.Size.laneRestWidth) * 2, alignment: .topLeading)
        .background(appearance.color(\.lane))
        .task(id: inletID) { await loadSpaces() }
    }

    private var spaceLabel: Text {
        if let name = spaces.first(where: { $0.id == space })?.name { return Text(verbatim: name) }
        return appearance.text("stash.airtable.space.pick")
    }

    private var notice: Text {
        if loading { return appearance.text("stash.airtable.loading") }
        if let problem { return Text(verbatim: problem) }
        return appearance.text("stash.airtable.readOnly")
    }

    private func check(_ on: Bool) -> Text? {
        on ? appearance.text(SettingsKeys.menuCheck) : nil
    }

    private func loadSpaces() async {
        guard let port else { return }
        let inlet = port.inlet
        sheetRequest += 1
        spaces = []
        sheets = []
        tableID = nil
        viewID = nil
        loadedSpace = nil
        problem = nil
        spaceID = port.preset()
        loadingSheets = false
        loadingSpaces = true
        let found: [SourceChoice]?
        let failure: (any Error)?
        do {
            found = try await port.spaces()
            failure = nil
        } catch {
            found = nil
            failure = error
        }
        guard !Task.isCancelled, self.port?.inlet == inlet else { return }
        spaces = found ?? []
        if let failure { problem = message(failure) }
        loadingSpaces = false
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
        problem = nil
        loadingSheets = true
        do {
            let found = try await port.sheets(in: requested)
            guard mine == sheetRequest else { return }
            sheets = found
            if found.count == 1 { tableID = found.first?.id }
        } catch {
            guard mine == sheetRequest else { return }
            loadedSpace = nil
            problem = message(error)
        }
        loadingSheets = false
    }

    private func proceed() {
        guard let port, let sheet, let loadedSpace, loadedSpace == space else { return }
        chosen = DatasetLink(kind: port.kind, inlet: port.inlet, space: loadedSpace,
                             spaceName: spaces.first { $0.id == loadedSpace }?.name ?? "",
                             table: sheet.id, tableName: sheet.name, view: viewID, cadence: cadence.seconds)
    }

    private func message(_ error: any Error) -> String {
        switch AirtableDatasetAdapter.failure(error) {
        case .notConnected: appearance.string("stash.airtable.failure.notConnected")
        case .offline: appearance.string("stash.airtable.failure.offline")
        case .rateLimited(let seconds): appearance.format("stash.airtable.failure.rateLimited", String(seconds))
        case .denied: appearance.string("stash.airtable.failure.denied")
        case .notFound: appearance.string("stash.airtable.failure.notFound")
        case .scopeMissing: appearance.string("stash.airtable.failure.scopeMissing")
        case .unreadable(let detail): appearance.format("stash.airtable.failure.unreadable", detail)
        case .missingFiles(let count): appearance.format("stash.airtable.failure.files", String(count))
        }
    }
}
