import AppKit
import Assistant
import Chrome
import Core
import Design
import Shell
import SwiftUI

struct AssistantFeedback: View {
    @Environment(\.appearance) private var appearance
    @Environment(\.assistantSurface) private var surface
    @Environment(\.session) private var session
    let turn: ConversationTurn
    let last: Bool
    @State private var asking = false
    @State private var copied = false

    static func key(_ feedback: Feedback) -> String {
        switch feedback {
        case .helpful: "shell.assistantFeedback.helpful"
        case .tooLong: "shell.assistantFeedback.tooLong"
        case .inaccurate: "shell.assistantFeedback.inaccurate"
        case .wrongFile: "shell.assistantFeedback.wrongFile"
        }
    }

    var body: some View {
        HStack(spacing: CGFloat(Tokens.Spacing.step4)) {
            if turn.feedback != nil {
                appearance.text("shell.assistantFeedback.thanks")
                    .typeStyle(Tokens.TextStyle.caption)
                    .foregroundStyle(appearance.color(surface.ink.tertiary))
                    .padding(.horizontal, CGFloat(Tokens.Spacing.step4))
            } else if asking {
                ForEach(Feedback.reasons, id: \.self) { reason in
                    TextButton(label: appearance.text(Self.key(reason)), kind: surface.button, size: .compact) { rate(reason) }
                }
            } else {
                symbol(.thumbUp, help: Self.key(.helpful)) { rate(.helpful) }
                symbol(.thumbDown, help: "shell.assistantFeedback.notHelpful") { asking = true }
            }
            symbol(copied ? .tick : .copy, help: copied ? "shell.assistantFeedback.copied" : "shell.assistantFeedback.copy", action: copy)
            if last {
                symbol(.retry, help: "shell.assistantFeedback.rephrase") { session?.rephraseAssistant() }
            }
        }
        .animation(appearance.ease(Tokens.Duration.toggle), value: asking)
        .preference(key: AssistantCritique.self, value: asking)
    }

    private func symbol(_ glyph: Icon, help: String, action: @escaping () -> Void) -> some View {
        SymbolButton(help: appearance.string(help), glyph: glyph, side: Tokens.Size.feedbackSide, glyphSize: Tokens.Size.iconSmall, tone: surface.ink.tertiary,
                     hoverTone: surface.ink.primary, ringed: false, hover: .fill, hoverFill: surface.hot, pressed: false, action: action)
    }

    private func rate(_ feedback: Feedback) {
        asking = false
        session?.rateAnswer(turn, feedback)
    }

    private func copy() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(ProseEngine.plain(turn.text), forType: .string)
        copied = true
    }
}

struct AssistantCritique: PreferenceKey {
    static let defaultValue = false

    static func reduce(value: inout Bool, nextValue: () -> Bool) {
        value = value || nextValue()
    }
}
