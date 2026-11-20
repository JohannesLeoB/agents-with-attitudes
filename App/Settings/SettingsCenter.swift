import Chrome
import Core
import Design
import Hub
import Observation
import Shell
import Stash
import SwiftUI

@MainActor @Observable
final class CenterChoice {
    private var chosen: [SettingsGroup: RowsLayout] = [:]

    func layout(_ group: SettingsGroup, gait: Gait) -> RowsLayout {
        chosen[group] ?? Self.standard(group, gait: gait)
    }

    func toggle(_ group: SettingsGroup, gait: Gait) {
        chosen[group] = layout(group, gait: gait).toggled
    }

    private static func standard(_ group: SettingsGroup, gait: Gait) -> RowsLayout {
        switch (group, gait) {
        case (.connections, .playful), (.areas, .playful), (.stashArea, .playful): .tiles
        default: .rows
        }
    }
}

struct SettingsAdd {
    let label: Text
    let disabled: Bool
    let run: () -> Void
}

enum SettingsCenterItem: Identifiable {
    case face(SettingsFace, separated: Bool)
    case add(SettingsAdd)

    var id: String {
        switch self {
        case .face(let face, _): face.id
        case .add: "add"
        }
    }
}

struct SettingsCenter: View {
    @Environment(\.appearance) private var appearance
    let context: SettingsContext
    @State private var scrolled = false
    @State private var hot: String?
    @State private var cassetteURLs: [URL]?

    private var state: SettingsState { context.state }

    var body: some View {
        let readings = context.readings
        let layout = context.center.layout(state.group, gait: state.gait)
        GeometryReader { proxy in
            VStack(spacing: 0) {
                head(shown: RowsLayout.offered(width: Double(proxy.size.width)) || layout == .tiles, layout: layout,
                     bad: context.count(of: state.group, readings))
                list(groups(readings), order: context.entryIDs(readings), layout: layout)
                    .readsScrollEdge($scrolled)
            }
        }
        .sheet(isPresented: Binding(get: { cassetteURLs != nil }, set: { if !$0 { cassetteURLs = nil } })) {
            SourceSetupView(title: appearance.string("stash.area.fromKassette.title"), urls: cassetteURLs ?? [],
                            commit: { try context.areas.create(from: $0, table: $1, mapping: $2, name: $3)?.result }) { cassetteURLs = nil }
        }
    }

    private var name: String { context.groupTitle.string(appearance.texts) }

    private func head(shown: Bool, layout: RowsLayout, bad: Int) -> some View {
        let view = HeadTool.layout(layout, appearance: appearance) {
            context.center.toggle(state.group, gait: state.gait)
        }
        return LaneHead(scrolled: scrolled, view: shown ? view : nil,
                        fold: LaneFold(desk: context.desk, lane: .center, name: name)) {
            HeaderTitle(text: Text(verbatim: name), count: bad > 0 ? Format.number(bad) : nil)
        } actions: {
            if state.group == .areas {
                SymbolButton(help: appearance.string("stash.area.fromKassette"), glyph: .save) {
                    cassetteURLs = SourceSetupView.pick(folder: EarthFolderStore.cassettes, title: appearance.string("stash.area.fromKassette.title"),
                                                         message: appearance.string("stash.source.pickMessage"))
                }
            }
        }
    }

    private func groups(_ readings: [ConnectorReading]) -> [RowsGroup<SettingsCenterItem>] {
        context.blocks(of: state.group, readings).compactMap { block in
            let add = add(block.id, readings)
            guard !block.ids.isEmpty || add != nil else { return nil }
            return RowsGroup(id: block.id, label: block.labelKey.map { appearance.text($0) }, detail: block.detailKey.map { appearance.text($0) },
                             items: items(block.ids, readings, add: add))
        }
    }

    private func items(_ ids: [String], _ readings: [ConnectorReading], add: SettingsAdd?) -> [SettingsCenterItem] {
        let faces = ids.map { SettingsFace(id: $0, context: context, readings: readings, appearance: appearance) }
        let following = faces.dropFirst().map { Optional($0.id) } + [add == nil ? nil : "add"]
        let rows = zip(faces, following).map { face, next in
            SettingsCenterItem.face(face, separated: next.map { state.front != face.id && state.front != $0 } ?? false)
        }
        return rows + (add.map { [SettingsCenterItem.add($0)] } ?? [])
    }

    private func add(_ block: String, _ readings: [ConnectorReading]) -> SettingsAdd? {
        switch state.group {
        case .connections, .mail:
            guard block == "mailAccounts" || block == "mailboxes", let reading = readings.first(where: { $0.info.listsAccounts }) else { return nil }
            return SettingsAdd(label: appearance.text("settings.accounts.add"), disabled: context.flow.busy || reading.sockets.isEmpty) {
                context.addMailAccount()
            }
        case .areas:
            return SettingsAdd(label: appearance.text("stash.area.new"), disabled: false) {
                do {
                    let id = try context.areas.create(title: context.areas.freeTitle(appearance.string("stash.area.newTitle")))
                    state.open(SettingsEntry.area(id).id)
                } catch { context.fail(error, appearance) }
            }
        case .stashArea(let area):
            guard let shelf = context.areas.shelves[area] else { return nil }
            return SettingsAdd(label: appearance.text("settings.datasets.add"), disabled: false) {
                do {
                    let dataset = try shelf.create(name: shelf.freeName(appearance.string("stash.dataset.defaultName")))
                    state.open(SettingsEntry.dataset(area: area, dataset: dataset.id).id)
                } catch { context.fail(error, appearance) }
            }
        default:
            return nil
        }
    }

    private func list(_ groups: [RowsGroup<SettingsCenterItem>], order: [String], layout: RowsLayout) -> some View {
        RowsOrTiles(groups: groups, layout: layout, size: .small) { item in
            switch item {
            case .face(let face, let separated):
                SettingsEntryRow(face: face, selected: state.front == face.id, separated: separated) { state.open(face.id) }
            case .add(let add):
                AddTile(label: add.label, layout: .rows, disabled: add.disabled, action: add.run)
            }
        } tile: { item in
            switch item {
            case .face(let face, _):
                OverviewTile(entry: entry(face), index: order.firstIndex(of: face.id) ?? 0, size: .small, hot: hot == face.id,
                             dimmed: hot != nil && hot != face.id, entrance: false, hover: .lift, aim: { hot = $0 })
            case .add(let add):
                AddTile(label: add.label, layout: .tiles, size: .small, disabled: add.disabled, action: add.run)
            }
        }
    }

    private func entry(_ face: SettingsFace) -> OverviewEntry {
        OverviewEntry(id: face.id, mark: face.mark, headline: Text(verbatim: face.title), headlineTruncation: face.titleTruncation, meta: face.meta.isEmpty ? nil : Text(verbatim: face.meta),
                      highlighted: face.bad, signal: face.bad, body: face.line, preview: "", current: state.front == face.id) {
            state.open(face.id)
        }
    }
}

struct SettingsEntryRow: View {
    @Environment(\.appearance) private var appearance
    let face: SettingsFace
    let selected: Bool
    let separated: Bool
    let action: () -> Void

    var body: some View {
        let ink = InkSet.of(selected)
        RichRow(selected: selected, separated: separated) {
            Mark(face.mark, inverted: selected)
                .overlay(alignment: .topTrailing) {
                    if face.bad { AlertDot(backdrop: selected ? \.inverse : \.lane) }
                }
        } title: {
            Text(verbatim: face.title)
                .lineLimit(1)
                .truncationMode(face.titleTruncation)
                .typeStyle(Tokens.TextStyle.bodyEmphasis)
                .foregroundStyle(appearance.color(ink.primary))
        } meta: {
            Text(verbatim: face.meta)
                .lineLimit(1)
                .typeStyle(Tokens.TextStyle.caption)
                .monospacedDigit()
                .foregroundStyle(appearance.color(face.bad && !selected ? \.signal : ink.tertiary))
        } lines: {
            Text(verbatim: face.line)
                .lineLimit(1)
                .typeStyle(Tokens.TextStyle.body)
                .foregroundStyle(appearance.color(ink.tertiary))
                .frame(height: Raster.line, alignment: .leading)
        }
        .contentShape(RoundedRectangle(cornerRadius: CGFloat(Tokens.Radius.row)))
        .onTapGesture(perform: action)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
        .accessibilityAction { action() }
    }
}
