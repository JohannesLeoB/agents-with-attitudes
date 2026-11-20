import Design
import Shell
import SwiftUI

public enum ConnectionState {
    case connected
    case connecting
    case working
    case notConnected
    case failed
    case unreadable
}

public struct ConnectionStatus: View {
    @Environment(\.appearance) private var appearance
    let state: ConnectionState
    let label: Text
    let inverted: Bool

    public init(state: ConnectionState, label: Text, inverted: Bool = false) {
        self.state = state
        self.label = label
        self.inverted = inverted
    }

    private var ink: InkSet { .of(inverted) }

    private var dotFill: KeyPath<Colors, ColorValue>? {
        switch state {
        case .connected: ink.primary
        case .failed: \.signal
        default: nil
        }
    }

    private var border: KeyPath<Colors, ColorValue> {
        switch state {
        case .connected: ink.primary
        case .connecting, .working, .notConnected: ink.line
        case .failed, .unreadable: \.signal
        }
    }

    private var foreground: KeyPath<Colors, ColorValue> {
        switch state {
        case .connected, .connecting, .working: ink.secondary
        case .notConnected: inverted ? ink.secondary : ink.tertiary
        case .failed, .unreadable: \.signal
        }
    }

    private var spins: Bool { state == .connecting || state == .working }

    public var body: some View {
        let dot = CGFloat(Tokens.Size.statusDot)
        let line = CGFloat(Tokens.Size.hairline)
        HStack(spacing: CGFloat(Tokens.Spacing.step8)) {
            ZStack {
                if let dotFill {
                    Circle().fill(appearance.color(dotFill))
                }
            }
            .frame(width: dot, height: dot)
            .overlay {
                Circle().strokeBorder(appearance.color(border), lineWidth: line)
            }
            .overlay {
                if spins {
                    Spinner(side: Tokens.Size.iconSmall, arc: .status, stroke: Tokens.Size.iconStroke,
                            tone: nil, round: true)
                }
            }
            label
                .lineLimit(1)
                .help(label)
        }
        .typeStyle(Tokens.TextStyle.caption)
        .foregroundStyle(appearance.color(foreground))
        .fixedSize()
    }
}
