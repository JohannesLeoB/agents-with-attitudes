import AppKit
import Carbon.HIToolbox
import Chrome
import Design
import Shell
import SwiftUI

struct LockScreen: View {
    @Environment(\.appearance) private var appearance
    let lock: LockState
    let name: String
    let initials: String

    private var error: String? {
        switch lock.phase {
        case .touchIDFailed: "shell.lock.touchFailed"
        case .passwordWrong: "shell.lock.passwordWrong"
        default: nil
        }
    }

    var body: some View {
        let mark = CGFloat(Tokens.Size.lockMarkSize)
        VStack(spacing: CGFloat(Tokens.Spacing.step16)) {
            Text(verbatim: initials)
                .typeStyle(Tokens.TextStyle.title)
                .tracking(CGFloat(Tokens.Tracking.mark * Tokens.TextSize.title))
                .lineLimit(1)
                .frame(width: mark, height: mark)
                .ring(Circle(), appearance.color(\.lineStrong))
            Text(verbatim: name)
                .typeStyle(Tokens.TextStyle.title)
                .lineLimit(1)
            if lock.phase.asksPassword { passwordActions } else { touchActions }
            if let error {
                appearance.text(error)
                    .typeStyle(Tokens.TextStyle.body)
                    .foregroundStyle(appearance.color(\.signal))
            }
        }
        .padding(CGFloat(Tokens.Spacing.step24))
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .foregroundStyle(appearance.color(\.ink))
        .background(appearance.color(\.ground))
        .contentShape(Rectangle())
        .eventMonitor(.keyDown) { sample in
            guard !sample.event.modifierFlags.contains(.command) else { return false }
            if [UInt16(kVK_Return), UInt16(kVK_ANSI_KeypadEnter)].contains(sample.event.keyCode) { lock.primary() }
            return true
        }
    }

    private var touchActions: some View {
        VStack(spacing: CGFloat(Tokens.Spacing.step8)) {
            if lock.touchID {
                TextButton(label: appearance.text(lock.phase == .touchID ? "shell.lock.touchWaiting" : "shell.lock.touch"), kind: .accent) {
                    lock.useTouchID()
                }
            }
            TextButton(label: appearance.text("shell.lock.usePassword"), kind: .plain) { lock.usePassword() }
        }
    }

    private var passwordActions: some View {
        HStack(spacing: CGFloat(Tokens.Spacing.step8)) {
            TextButton(label: appearance.text("shell.lock.unlock"), kind: .accent) { lock.usePassword() }
            if lock.touchID {
                TextButton(label: appearance.text("shell.lock.useTouch"), kind: .plain) { lock.backToTouchID() }
            }
        }
    }
}

extension View {
    func underLock(_ shut: Bool) -> some View {
        disabled(shut)
            .allowsHitTesting(!shut)
            .accessibilityHidden(shut)
            .environment(\.appLocked, shut)
    }
}
