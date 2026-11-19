import AppKit
import Assistant
import Chrome
import Core
import Design
import Shell
import SwiftUI

struct AssistantInput: View {
    @Environment(\.appearance) private var appearance
    @Environment(\.assistantSurface) private var surface
    @Bindable var chat: ChatState
    let off: Bool
    let files: Bool
    let attach: () -> Void
    let send: () -> Void
    let close: () -> Void
    @FocusState private var focused: Bool

    private var ready: Bool { !off && chat.canSend }

    var body: some View {
        HStack(spacing: CGFloat(Tokens.Spacing.step4)) {
            SymbolButton(help: appearance.string(files ? "shell.action.attach" : "shell.symbolButton.assistantAttachOff.tooltip"),
                         glyph: .attach, disabled: !files, tone: nil, hoverTone: nil, ringed: false, hover: .fill, hoverFill: surface.hot, pressed: false,
                         action: attach)
            ZStack(alignment: .leading) {
                if chat.draft.isEmpty {
                    appearance.text("shell.assistantInput.field")
                        .lineLimit(1)
                        .opacity(SheetValues.placeholderOpacity)
                        .allowsHitTesting(false)
                }
                TextField("", text: $chat.draft)
                    .textFieldStyle(.plain)
                    .focused($focused)
                    .disabled(off)
                    .onSubmit {
                        if chat.mentioning != nil, let first = chat.suggestions.first {
                            chat.mention(first)
                        } else {
                            send()
                        }
                    }
                    .onKeyPress(.escape) {
                        close()
                        return .handled
                    }
                    .accessibilityLabel(appearance.text("shell.assistantInput.field"))
            }
            .padding(.horizontal, CGFloat(Tokens.Spacing.step4))
            .frame(maxWidth: .infinity)
            if chat.busy {
                SymbolButton(help: appearance.string("shell.assistantInput.stop"), glyph: .stop, disabled: false, dimmed: false,
                             tone: surface.sendTone, hoverTone: nil, ringed: false, plate: surface.ink.primary, hover: .none,
                             pressed: false) { chat.stop() }
            } else {
                SymbolButton(help: appearance.string("shell.action.send"), glyph: .send, disabled: !ready, dimmed: false,
                             tone: ready ? surface.sendTone : surface.ink.tertiary, hoverTone: nil,
                             ringed: false, plate: ready ? surface.ink.primary : nil, hover: .none,
                             pressed: false, action: send)
            }
        }
        .padding(.leading, CGFloat(Tokens.Spacing.step4))
        .padding(.trailing, CGFloat(Tokens.Spacing.step8))
        .frame(height: CGFloat(Tokens.Size.assistantFieldHeight))
        .background(RoundedRectangle(cornerRadius: CGFloat(Tokens.Radius.row)).fill(appearance.color(surface.field)))
        .opacity(off ? Tokens.Opacity.disabled : 1)
        .eventMonitor(.keyDown, active: focused && files) { sample in
            guard sample.event.modifierFlags.contains(.command), sample.event.charactersIgnoringModifiers == "v",
                  let drops = AssistantDrop.pasted() else { return false }
            Task { await chat.attach(drops) }
            return true
        }
        .task {
            try? await Task.sleep(for: .seconds(Tokens.Duration.toggle))
            focused = true
        }
    }
}
