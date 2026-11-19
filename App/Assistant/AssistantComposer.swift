import Assistant
import Chrome
import Core
import Design
import Shell
import SwiftUI

struct AssistantComposer: View {
    @Environment(\.appearance) private var appearance
    @Environment(\.assistantSurface) private var surface
    let session: AppSession
    var close: () -> Void = {}

    private var chat: ChatState { session.chat }

    var body: some View {
        let off = session.assistantOff
        VStack(spacing: CGFloat(Tokens.Spacing.step8)) {
            if off {
                notice("shell.assistantCard.off", offered: session.assistantOffersSettings, open: session.openAssistantSettings)
            } else if let key = session.assistantConnectionKey {
                notice(key, offered: true, open: session.openAssistantConnection)
            }
            if !off {
                if surface == .panel {
                    AssistantScope(open: session.openAssistantArea, fresh: session.startConversation)
                }
                if !chat.mentions.isEmpty || chat.mentioning != nil {
                    AssistantMentions(session: session)
                        .padding(.horizontal, surface.inset)
                }
            }
            if !chat.pending.isEmpty {
                ChipWrapLayout(gap: CGFloat(Tokens.Spacing.step8)) {
                    ForEach(chat.pending) { pending in
                        AttachmentChip(name: pending.file.fileName, inverted: surface == .panel, removeKey: "shell.chipRemove.assistant.tooltip",
                                       onRemove: { chat.removePending(pending.id) }) {
                            Glyph.small(.doc)
                        } removeGlyph: {
                            Glyph.tiny(.close)
                        }
                    }
                }
                .padding(.horizontal, surface.inset)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            AssistantInput(chat: chat, off: off, files: session.assistantFiles, attach: session.attachToAssistant, send: session.askAssistant,
                           close: close)
        }
    }

    private func notice(_ key: String, offered: Bool, open: @escaping () -> Void) -> some View {
        BlockNotice(kind: .warning, title: appearance.text(key), inverted: surface == .panel) {
            if offered {
                TextButton(label: appearance.text("shell.action.openSettings"), kind: surface.button, plate: surface.primaryPlate, action: open)
            }
        }
    }
}
