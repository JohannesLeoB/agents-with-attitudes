import AppKit
import Assistant
import Chrome
import Core
import Design
import Shell
import SwiftUI

struct HandoutCard: View {
    @Environment(\.appearance) private var appearance
    @Environment(\.assistantSurface) private var surface
    @Environment(\.session) private var session
    let handout: Handout
    @State private var note: Note?

    private enum Note {
        case copied
        case saved(HandoutSave)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: CGFloat(Tokens.Spacing.step8)) {
            AssistantCard(kindKey: "shell.assistantCard.kind.handout",
                          title: appearance.format("shell.assistantCard.handoutTitle", handout.title, handout.order), line: line)
            HStack(spacing: CGFloat(Tokens.Spacing.step8)) {
                TextButton(label: appearance.text("shell.assistantCard.handoutCopy"), kind: surface.primary, plate: surface.primaryPlate, action: copy)
                TextButton(label: appearance.text("shell.assistantCard.handoutSave"), kind: surface.button, action: save)
            }
        }
    }

    private var line: String? {
        switch note {
        case .copied: appearance.string("shell.assistantCard.handoutCopied")
        case .saved(.saved(let name)): appearance.format("shell.assistantCard.handoutSaved", name)
        case .saved(.kept(let name)): appearance.format("shell.assistantCard.handoutKept", name)
        case .saved(.failed): appearance.string("shell.assistantCard.handoutUnsaved")
        case nil: handout.target.isEmpty ? nil : appearance.format("shell.assistantCard.handoutTarget", handout.target)
        }
    }

    private func copy() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(handout.text, forType: .string)
        note = .copied
    }

    private func save() {
        guard let session else { return }
        note = .saved(session.saveHandout(handout))
    }
}
