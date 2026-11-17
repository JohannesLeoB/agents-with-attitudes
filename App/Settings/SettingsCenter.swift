import Chrome
import Core
import Design
import Hub
import Observation
import Shell
import SwiftUI

@MainActor @Observable
final class CenterChoice {
    private var chosen: [SettingsGroup: RowsLayout] = [:]

    func layout(_ group: SettingsGroup) -> RowsLayout {
        chosen[group] ?? (group == .connections ? .tiles : .rows)
    }

    func toggle(_ group: SettingsGroup) {
        chosen[group] = layout(group).toggled
    }
}

struct SettingsCenter: View {
    @Environment(\.appearance) private var appearance
    let context: SettingsContext
    @State private var scrolled = false
    @State private var hot: String?

    private var state: SettingsState { context.state }

    private struct EntryGroup: Identifiable {
        let id: String
        let label: Text?
        let faces: [SettingsFace]
    }

    var body: some View {
        let readings = context.readings
        let groups = groups(readings)
        let layout = context.center.layout(state.group)
        GeometryReader { proxy in
            VStack(spacing: 0) {
                head(shown: RowsLayout.offered(width: Double(proxy.size.width)) || layout == .tiles, layout: layout,
                     bad: IntegrationReadEngine.badCount(readings))
                switch layout {
                case .rows: rows(groups)
                case .tiles: tiles(groups)
                }
            }
        }
    }

    private func head(shown: Bool, layout: RowsLayout, bad: Int) -> some View {
        let name = appearance.string(state.group.key)
        let view = HeadTool.layout(layout, help: appearance.string(layout == .tiles ? "settings.view.rows" : "settings.view.tiles")) {
            context.center.toggle(state.group)
        }
        return LaneHead(scrolled: scrolled, lane: .center, view: shown ? view : nil,
                        fold: LaneFold(desk: context.desk, lane: .center, name: name)) {
            HeaderTitle(text: Text(verbatim: name), count: state.group == .connections && bad > 0 ? Format.number(bad) : nil)
        }
    }

    private func groups(_ readings: [IntegrationReading]) -> [EntryGroup] {
        func faces(_ ids: [String]) -> [SettingsFace] {
            ids.map { SettingsFace(id: $0, context: context, readings: readings, appearance: appearance) }
        }
        guard state.group == .connections else {
            return [EntryGroup(id: state.group.rawValue, label: nil, faces: faces(state.group.sections.map(\.rawValue)))]
        }
        let keys = SettingsSection.keyInventory.rawValue
        return [EntryGroup(id: "integrations", label: nil, faces: faces(context.entryIDs(readings).filter { $0 != keys })),
                EntryGroup(id: "keys", label: appearance.text("settings.tiles.keys"), faces: faces([keys]))]
    }

    private func rows(_ groups: [EntryGroup]) -> some View {
        ScrollView {
            VStack(spacing: 0) {
                ForEach(groups) { group in
                    if let label = group.label { SectionHead(text: label) }
                    ForEach(Array(group.faces.enumerated()), id: \.element.id) { index, face in
                        let selected = state.front == face.id
                        let next = group.faces.indices.contains(index + 1) ? group.faces[index + 1] : nil
                        SettingsEntryRow(face: face, selected: selected,
                                         separated: next.map { !selected && state.front != $0.id } ?? false) {
                            state.open(face.id)
                        }
                    }
                }
            }
            .padding(.horizontal, Raster.listInset)
            .padding(.vertical, Raster.contentTop)
        }
        .scrollIndicators(.never)
        .scrollEdge($scrolled)
    }

    private func tiles(_ groups: [EntryGroup]) -> some View {
        let shown = groups.map { group in
            OverviewGroup(id: group.id, label: group.label, entries: group.faces.map { face in
                OverviewEntry(id: face.id, mark: .text(face.mark), headline: Text(verbatim: face.title), meta: face.meta.isEmpty ? nil : Text(verbatim: face.meta),
                              highlighted: face.bad, body: face.line, preview: "", current: state.front == face.id) {
                    state.open(face.id)
                }
            })
        }
        return OverviewGrid(groups: shown, size: .small, hot: hot, still: true, aim: { hot = $0 })
            .scrollEdge($scrolled)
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
            Mark(inverted: selected) { Text(verbatim: face.mark) }
                .overlay(alignment: .topTrailing) {
                    if face.bad { AlertDot(backdrop: selected ? \.inverse : \.lane) }
                }
        } title: {
            Text(verbatim: face.title)
                .lineLimit(1)
                .font(.face(Tokens.TextSize.body, weight: Tokens.Weight.medium))
                .foregroundStyle(appearance.color(ink.primary))
        } meta: {
            Text(verbatim: face.meta)
                .lineLimit(1)
                .font(.face(Tokens.TextSize.small))
                .monospacedDigit()
                .foregroundStyle(appearance.color(face.bad && !selected ? \.signal : ink.tertiary))
        } lines: {
            Text(verbatim: face.line)
                .lineLimit(1)
                .font(.face(Tokens.TextSize.body))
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
