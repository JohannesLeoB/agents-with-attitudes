import AppKit
import Assistant
import Chrome
import Design
import SwiftUI

struct AssistantCard: View {
    @Environment(\.appearance) private var appearance
    @Environment(\.assistantSurface) private var surface
    let kindKey: String
    let title: String
    let line: String?
    var addressed = false
    var link: URL?

    var body: some View {
        VStack(alignment: .leading, spacing: CGFloat(Tokens.Spacing.step4)) {
            appearance.text(kindKey)
                .typeStyle(Tokens.TextStyle.caption)
                .foregroundStyle(appearance.color(surface.ink.tertiary))
            Text(verbatim: title)
                .typeStyle(Tokens.TextStyle.bodyEmphasis)
                .fixedSize(horizontal: false, vertical: true)
            if let line {
                Text(verbatim: addressed ? appearance.format("shell.action.to", line) : line)
                    .typeStyle(Tokens.TextStyle.caption)
                    .foregroundStyle(appearance.color(surface.ink.tertiary))
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let link {
                TextButton(label: appearance.text("shell.assistantCard.openCalendar"), kind: .accent) { NSWorkspace.shared.open(link) }
            }
        }
        .padding(.vertical, CGFloat(Tokens.Spacing.step8))
        .padding(.horizontal, Raster.rowInset)
        .frame(maxWidth: .infinity, alignment: .leading)
        .plate(surface.field)
    }
}

extension AssistantCard {
    init(draft: DraftSummary) {
        self.init(kindKey: Self.kindKey(draft.kind), title: draft.title, line: draft.line, addressed: draft.kind == .mail, link: draft.link)
    }

    private static func kindKey(_ kind: DraftSummary.Kind) -> String {
        switch kind {
        case .mail: "shell.assistantCard.kind.mail"
        case .contact: "shell.assistantCard.kind.contact"
        case .task: "shell.assistantCard.kind.task"
        case .appointment: "shell.assistantCard.kind.appointment"
        case .file: "shell.assistantCard.kind.file"
        case .calendar: "shell.assistantCard.kind.calendar"
        }
    }
}
