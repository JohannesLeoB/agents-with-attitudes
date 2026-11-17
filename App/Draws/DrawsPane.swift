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
    let mail: (String, String) -> Bool
    let canMail: () -> Bool

    var toast: AnyView? { AnyView(DrawsToast(draws: draws)) }

    func ownsHead(_ lane: LaneKind) -> Bool { true }

    func title(_ lane: LaneKind) -> PaneTitle? {
        switch lane {
        case .leading: .key("app.draws")
        case .center: .key(draws.editor.key)
        case .trailing: .key("app.draws.lane.trailing")
        }
    }

    func content(_ lane: LaneKind) -> AnyView {
        switch lane {
        case .leading: AnyView(EditorLane(draws: draws, folders: folders, desk: desk))
        case .center: AnyView(CanvasLane(draws: draws, desk: desk))
        case .trailing: AnyView(InspectorLane(draws: draws, desk: desk, mail: mail, canMail: canMail))
        }
    }
}

struct DrawsToast: View {
    @Environment(\.appearance) private var appearance
    let draws: DrawsState

    var body: some View {
        if let failure = draws.failure {
            ToastView(message: appearance.text(failure == .unwritable ? "draws.failure.unwritable" : failure.key), failed: true) {
                draws.dismissFailure()
            }
        }
    }
}

struct DrawsHeadTools: View {
    @Environment(\.appearance) private var appearance
    let desk: DeskState
    let lane: LaneKind
    let name: String

    var body: some View {
        let open = desk.widths.all.filter { $0 > desk.measure.laneFolded }.count
        if lane == .center {
            let maxed = desk.laneMode(desk.currentID).maximized == .center
            SymbolButton(help: maxed ? appearance.string("settings.account.back") : appearance.format("mail.grow.named", name),
                         glyph: maxed ? .shrink : .expand, pressed: false) { desk.toggleMaximize(.center) }
        }
        if open > 1 {
            SymbolButton(help: appearance.format("mail.fold.named", name), glyph: .minus, pressed: lane != .center) { desk.toggleFold(lane) }
        }
    }
}

struct SectionMark: View {
    @Environment(\.appearance) private var appearance
    let label: Text
    let detail: Text?

    init(label: Text, detail: Text? = nil) {
        self.label = label
        self.detail = detail
    }

    var body: some View {
        HStack(spacing: CGFloat(Tokens.Spacing.step8)) {
            label
                .typeStyle(Tokens.TextStyle.mark)
                .foregroundStyle(appearance.color(\.inkTertiary))
                .lineLimit(1)
            Spacer(minLength: 0)
            if let detail {
                detail
                    .designText(\.inkTertiary, size: Tokens.TextSize.small)
                    .monospacedDigit()
                    .lineLimit(1)
            }
        }
        .padding(.top, CGFloat(Tokens.Spacing.step8))
        .frame(height: CGFloat(Tokens.Spacing.step36), alignment: .bottom)
    }
}

enum DrawsIcon {
    static func editor(_ kind: EditorKind) -> Icon {
        switch kind {
        case .survey: .survey
        case .sketch: .sketch
        case .configurator: .configurator
        case .board: .board
        case .plan: .plan
        case .compare: .compare
        case .render: .render
        }
    }

    static func tool(_ tool: CanvasMode) -> Icon {
        switch tool {
        case .select: .select
        case .line: .line
        case .measure: .measure
        case .symbol: .symbol
        case .text: .text
        }
    }

    static func tone(_ tone: LayerTone, _ appearance: Appearance) -> Color {
        switch tone {
        case .ink: appearance.color(\.ink)
        case .inkSecondary: appearance.color(\.inkSecondary)
        case .inkTertiary: appearance.color(\.inkTertiary)
        case .coral: appearance.mood(\.coral)
        case .apricot: appearance.mood(\.apricot)
        case .rose: appearance.mood(\.rose)
        }
    }
}

@MainActor
enum DrawsText {
    static func kind(_ segment: Segment, _ appearance: Appearance) -> String {
        guard segment.kind == .drawers else { return appearance.string(segment.kind.key) }
        return segment.count == 1 ? appearance.string("draws.kind.drawers.one") : appearance.format(segment.kind.key, String(segment.count))
    }

    static func meta(count: Int, total: Int, _ appearance: Appearance) -> String {
        count == 1 ? appearance.format("draws.edition.meta.one", Format.number(total))
            : appearance.format("draws.edition.meta", String(count), Format.number(total))
    }

    static func project(_ draws: DrawsState, _ appearance: Appearance) -> String {
        draws.project?.title ?? appearance.string("draws.project.none")
    }
}
