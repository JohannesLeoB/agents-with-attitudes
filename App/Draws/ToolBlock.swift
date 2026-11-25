import Chrome
import Core
import Design
import Draws
import Shell
import SwiftUI

/// Right lane, first: the tools that work on the piece, then how it is shown.
struct ToolBlock: View {
    @Environment(\.appearance) private var appearance
    enum Part { case tools, view }

    let draws: DrawsState
    let surfaces: DrawsSurfaces
    let part: Part
    @State private var zoomAnchor = AnchorBox()
    @State private var layoutAnchor = AnchorBox()

    var body: some View {
        @Bindable var draws = draws
        if part == .tools, hasTools {
            LaneSection(id: "draws.tools", title: appearance.string("draws.tools")) {
            ChipWrapLayout(gap: CGFloat(Tokens.Spacing.step4)) {
                tools
            }
            .padding(.horizontal, Raster.markEdge)
            .padding(.vertical, CGFloat(Tokens.Spacing.step8))
            if draws.editor == .draw, draws.tool == .pen, !draws.setup.sketch.penWidths.isEmpty {
                FieldRow(label: appearance.text("draws.pen.width")) {
                    SegmentedControl(options: draws.setup.sketch.penWidths.map { width in
                                         SegmentOption(id: width, label: Text(verbatim: appearance.format("draws.pen.points",
                                                                                                           Format.amount(width, digits: width.rounded() == width ? 0 : 1, locale: appearance.locale))))
                                     },
                                     selection: $draws.penWidth)
                        .fixedSize()
                }
            }
            if draws.editor == .draw, Self.snapping.contains(draws.tool) {
                snap
            }
            }
        }
        if part == .view, hasView {
            LaneSection(id: "draws.view", title: appearance.string("draws.view")) {
            if let overlay = draws.overlay, draws.editor == .compare {
                FieldRow(label: appearance.text("draws.view.look")) {
                    SegmentedControl(options: SheetOverlay.Look.allCases.map { SegmentOption(id: $0, label: appearance.text($0.key)) },
                                     selection: Binding(get: { overlay.look }, set: { draws.overlay?.look = $0 }))
                        .fixedSize()
                }
            }
            if draws.editor == .plan {
                FieldRow(label: appearance.text("draws.layout.choose")) {
                    ChoiceButton(label: appearance.text(layoutKey(draws.packs.layout(draws.layout)?.id)), entries: { layoutEntries }, anchor: layoutAnchor)
                }
            }
            if showsUnderlay {
                FieldRow(label: appearance.text("draws.underlay")) {
                    ToggleSwitch(isOn: $draws.underlay, labelKey: "draws.underlay")
                }
            }
            if let zoom {
                FieldRow(label: appearance.text("draws.view.size"), line: false) {
                    TextButton(label: Text(verbatim: zoom.value), size: .compact, pressed: false) { zoomAnchor.showMenu(zoom.entries()) }
                        .monospacedDigit()
                        .fixedSize()
                        .help(Text(verbatim: zoom.help))
                        .background { AnchorMarker(box: zoomAnchor) }
                }
            }
            }
        }
    }

    /// Tools whose points catch on ends, angles and lengths; their catch settings stand right under the tools.
    static let snapping: Set<CanvasMode> = [.line, .measure, .calibrate]

    @ViewBuilder
    private var snap: some View {
        @Bindable var draws = draws
        let setup = draws.setup.sketch
        FieldRow(label: appearance.text("draws.sketch.snap.ends")) {
            ToggleSwitch(isOn: $draws.sketchSnap.endpoints, labelKey: "draws.sketch.snap.ends")
        }
        if !setup.angleSteps.isEmpty {
            FieldRow(label: appearance.text("draws.sketch.snap.angle")) {
                SegmentedControl(options: setup.angleSteps.map { SegmentOption(id: $0, label: step($0, unit: "draws.sketch.angle")) },
                                 selection: $draws.sketchSnap.angleStep)
                    .fixedSize()
            }
        }
        if !setup.lengthSteps.isEmpty {
            FieldRow(label: appearance.text("draws.sketch.snap.length")) {
                SegmentedControl(options: setup.lengthSteps.map { SegmentOption(id: $0, label: step($0, unit: "draws.sketch.number")) },
                                 selection: $draws.sketchSnap.lengthStep)
                    .fixedSize()
            }
        }
    }

    private func step(_ value: Double, unit: String) -> Text {
        value == 0 ? appearance.text("draws.sketch.off") : Text(verbatim: appearance.format(unit, Format.number(Int(value))))
    }


    private var hasTools: Bool {
        switch draws.editor {
        case .draw: true
        case .board: draws.editingMaster != nil
        case .compare: draws.overlay != nil
        case .configurator, .plan, .render, .files: false
        }
    }

    private var hasView: Bool {
        (draws.editor == .compare && draws.overlay != nil) || draws.editor == .plan || showsUnderlay || zoom != nil
    }

    private var showsUnderlay: Bool {
        switch draws.editor {
        case .configurator: draws.room.kind == .photo && draws.photo != nil
        case .draw: draws.sketch.underlay != nil
        case .plan, .compare, .board, .render, .files: false
        }
    }

    @ViewBuilder
    private var tools: some View {
        switch draws.editor {
        case .draw:
            ForEach(CanvasMode.working.filter { $0 != .symbol }) { tool in
                TextButton(label: appearance.text(tool.key), kind: draws.tool == tool ? .accent : .neutral, size: .compact, pressed: false,
                           action: { draws.tool = tool }) {
                    Glyph(DrawsIcon.tool(tool))
                }
                .fixedSize()
            }
        case .board:
            TextButton(label: appearance.text("draws.board.add.field"), size: .compact, pressed: false, action: { draws.addField() }) {
                Glyph(.text)
            }
            .fixedSize()
        case .compare:
            if let overlay = draws.overlay {
                TextButton(label: appearance.text("draws.overlay.pick"), kind: overlay.picking ? .accent : .neutral, size: .compact, pressed: false,
                           action: { draws.overlay?.picking.toggle() }) {
                    Glyph(.calibrate)
                }
                .fixedSize()
                .help(appearance.text("draws.overlay.pick.help"))
            }
        case .configurator, .plan, .render, .files:
            EmptyView()
        }
    }

    private func layoutKey(_ id: String?) -> String {
        "draws.layout." + (id ?? "")
    }

    private var layoutEntries: [MenuEntry] {
        let chosen = draws.packs.layout(draws.layout)?.id
        return draws.packs.layouts.map { layout in
            .row(MenuItem(id: "layout." + layout.id, label: appearance.text(layoutKey(layout.id)), checked: layout.id == chosen) {
                draws.choose(layout: layout.id)
            })
        }
    }

    /// How large the surface shows, and the menu behind it.
    private var zoom: (value: String, help: String, entries: () -> [MenuEntry])? {
        guard let desk = surfaces.desk(draws) else { return nil }
        let entries = { SurfaceView.entries(desk, appearance, pages: draws.editor == .board, turns: draws.editor != .plan) }
        if draws.editor == .draw {
            let ratio = Format.number(Int((PlanEngine.pointsPerMillimetre / desk.surface.scale).rounded()))
            return (appearance.format("draws.zoom.ratio", ratio), appearance.format("draws.sketch.fit", ratio), entries)
        }
        let share = Format.number(Int((desk.surface.scale / desk.unit * 100).rounded()))
        return (appearance.format("draws.zoom.share", share), appearance.format(draws.editor == .plan ? "draws.plan.zoom" : "draws.board.zoom", share), entries)
    }
}
