import Assistant
import Chrome
import Core
import Design
import Hub
import Mail
import Shell
import SwiftUI

struct InboxLane: View {
    let session: AppSession
    let lane: LaneKind

    var body: some View {
        content
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    @ViewBuilder
    private var content: some View {
        switch lane {
        case .leading: FolderLane(session: session)
        case .center: MessageLane(session: session).switchGlass()
        case .trailing: StackLane(session: session).switchGlass()
        }
    }
}

private struct SwitchGlass: ViewModifier {
    @Environment(\.appearance) private var appearance
    @Environment(\.session) private var session

    func body(content: Content) -> some View {
        let on = session?.mailboxSwitching ?? false
        let timing = on ? appearance.ease(Tokens.Duration.switchIn, Tokens.Easing.glassIn) : appearance.ease(Tokens.Duration.switchOut, Tokens.Easing.glassOut)
        content.overlay {
            Rectangle()
                .fill(appearance.color(\.lane).opacity(Tokens.Opacity.switchGlass))
                .opacity(on ? 1 : 0)
                .animation(timing, value: on)
                .allowsHitTesting(false)
        }
    }
}

extension View {
    func switchGlass() -> some View {
        modifier(SwitchGlass())
    }
}

extension InboxState {
    func extend(_ window: inout Int, total: Int) {
        if window < total {
            window += Tokens.Count.listWindowStep
        } else if listTail != nil {
            Task { await loadTail() }
        }
    }
}
