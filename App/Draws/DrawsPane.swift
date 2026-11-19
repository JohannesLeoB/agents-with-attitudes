import Assistant
import Chrome
import Core
import Design
import Draws
import Project
import Shell
import SwiftUI

@MainActor
struct DrawsPane: Pane {
    let draws: DrawsState
    let folders: FolderConnectorState
    let desk: DeskState
    let mail: (String, String, URL?) -> Bool
    let canMail: () -> Bool
    let drag: DrawsDrag

    var toast: AnyView? { AnyView(DrawsToast(draws: draws, drag: drag)) }

    var brief: AreaBrief? {
        let zones = draws.zones
        let zone = zones.indices.contains(draws.selectedZone) ? zones[draws.selectedZone] : nil
        let segments = draws.segments
        let index = draws.selectedSegment
        let cabinet = segments.indices.contains(index)
            ? [String(index + 1), String(segments[index].width), draws.cabinet(at: index)?.kind.rawValue ?? "", segments[index].code]
                .filter { !$0.isEmpty }.joined(separator: " ")
            : Self.dash
        let zoneName = zone.map { $0.name.isEmpty ? String(draws.selectedZone + 1) : $0.name } ?? Self.dash
        return AreaBrief(role: "assistant.role.draws", name: draws.project?.title ?? "", kits: [.notes, .files, .projects, .workbench, .draws],
                         focus: "assistant.focus.draws",
                         details: [draws.project?.title ?? Self.dash, draws.current?.letter ?? Self.dash, draws.stage.rawValue, draws.editor.rawValue,
                                   zoneName, String(zones.count), cabinet])
    }

    private static let dash = "\u{2013}"

    func floating() -> AnyView? {
        AnyView(DrawsDragLayer(draws: draws, drag: drag))
    }

    func undo() -> Bool {
        draws.undo()
    }

    func ownsHead(_ lane: LaneKind) -> Bool { true }

    func title(_ lane: LaneKind) -> PaneTitle? {
        switch lane {
        case .leading: .key(draws.editor.key)
        case .center: draws.project.map { .verbatim($0.title) } ?? .key("area.draws")
        case .trailing: .key("area.draws.lane.trailing")
        }
    }

    func marks(_ lane: LaneKind, height: Double) -> AnyView? {
        AnyView(DrawsRail(draws: draws, desk: desk, lane: lane, height: height))
    }

    func content(_ lane: LaneKind) -> AnyView {
        switch lane {
        case .leading: AnyView(EditorLane(draws: draws, folders: folders, desk: desk, drag: drag))
        case .center: AnyView(CanvasLane(draws: draws, desk: desk, drag: drag, mail: mail, canMail: canMail))
        case .trailing: AnyView(InspectorLane(draws: draws, desk: desk))
        }
    }
}

struct DrawsRail: View {
    @Environment(\.appearance) private var appearance
    let draws: DrawsState
    let desk: DeskState
    let lane: LaneKind
    let height: Double

    var body: some View {
        LaneRail(marks: Array(marks.prefix(room)) + accent)
    }

    private var room: Int {
        max(1, Int((height - Tokens.Size.stripReserveTop - Tokens.Size.stripReserveBottom) / Tokens.Size.rowHeight))
    }

    private var marks: [RailMark] {
        switch lane {
        case .leading:
            switch draws.editor {
            case .configurator:
                return draws.zones.indices.map { index in
                    RailMark(id: "zone." + String(index), face: .text(String(index + 1)),
                             help: Text(verbatim: DrawsText.zone(draws.zones[index], at: index, appearance)),
                             selected: index == draws.selectedZone) { draws.selectZone(index) }
                }
            case .plan, .draw, .board, .render:
                return draws.editor.layers.map { layer in
                    let visible = !draws.isHidden(layer)
                    return RailMark(id: layer.id, face: .icon(visible ? .eye : .eyeOff), help: appearance.text(layer.key), selected: false) {
                        draws.toggle(layer)
                    }
                }
            }
        case .center:
            return draws.variants.map { variant in
                RailMark(id: variant.id, face: .text(variant.letter), help: Text(verbatim: DrawsText.variant(variant.letter, appearance)),
                         selected: variant.id == draws.currentID) {
                    draws.select(variant.id)
                    desk.unfold(.center)
                }
            }
        case .trailing:
            guard let variant = draws.current else { return [] }
            let name = DrawsText.variant(variant.letter, appearance)
            return [RailMark(id: "card." + variant.id, face: .text(variant.letter), help: Text(verbatim: name), selected: false) {
                desk.unfold(.trailing)
            }]
        }
    }

    private var accent: [RailMark] {
        switch lane {
        case .leading:
            let editor = draws.editor
            let main = EditorAction.main(of: editor)
            return [RailMark(id: "editor", face: .icon(main?.glyph ?? DrawsIcon.editor(editor)), help: appearance.text(main?.key ?? editor.key),
                             selected: false, dot: draws.surveyChanged, accent: true) {
                if let main, main.ready(draws) { main.run(draws) } else { desk.unfold(.leading) }
            }]
        case .center, .trailing:
            return []
        }
    }
}

struct DrawsToast: View {
    @Environment(\.appearance) private var appearance
    let draws: DrawsState
    let drag: DrawsDrag

    var body: some View {
        if let failure = draws.failure {
            ToastView(message: appearance.text(failure == .unwritable ? "draws.failure.unwritable" : failure.key), failed: true) {
                draws.dismissFailure()
            }
        } else if let removed = drag.removed {
            ToastView(message: Text(verbatim: appearance.format("draws.library.removed", removed)), undoLabel: appearance.text("shell.action.undo"),
                      onUndo: {
                          draws.undo()
                          drag.removed = nil
                      }, onDismiss: { drag.removed = nil })
                .id(removed)
        }
    }
}
