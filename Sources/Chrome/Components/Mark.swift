import AppKit
import Design
import Shell
import SwiftUI

public enum MarkSize {
    case small
    case regular
    case large

    var side: CGFloat {
        switch self {
        case .small: CGFloat(Tokens.Size.chipHeight)
        case .regular: CGFloat(Tokens.Size.symbolSize)
        case .large: CGFloat(Tokens.Size.markLarge)
        }
    }
}

public enum MarkOutline {
    case circle
    case square
}

public enum MarkFill {
    case rest
    case filled
    case signal
}

public struct Mark<Content: View>: View {
    @Environment(\.appearance) private var appearance
    let size: MarkSize
    let shape: MarkOutline
    let fill: MarkFill
    let inverted: Bool
    let tone: KeyPath<Colors, ColorValue>?
    let ink: Color?
    let content: Content

    public init(size: MarkSize = .regular, shape: MarkOutline = .circle, fill: MarkFill = .rest, inverted: Bool = false,
                tone: KeyPath<Colors, ColorValue>? = nil, ink: Color? = nil, @ViewBuilder content: () -> Content) {
        self.size = size
        self.shape = shape
        self.fill = fill
        self.inverted = inverted
        self.tone = tone
        self.ink = ink
        self.content = content()
    }

    private var set: InkSet { .of(inverted) }

    private var outline: RoundedRectangle {
        RoundedRectangle(cornerRadius: shape == .circle ? size.side / 2 : CGFloat(Tokens.Radius.mark))
    }

    private var background: Color {
        switch fill {
        case .rest:
            switch size {
            case .small: appearance.color(\.lane)
            case .regular: Color.clear
            case .large: appearance.color(\.well)
            }
        case .filled: ink ?? appearance.color(set.primary)
        case .signal: appearance.color(\.signal)
        }
    }

    private var foreground: Color {
        switch fill {
        case .rest: ink ?? appearance.color(tone ?? (size == .large ? \.ink : set.secondary))
        case .filled: appearance.color(inverted ? \.ink : \.lane)
        case .signal: appearance.color(\.onSignal)
        }
    }

    private var logo: Bool {
        guard let face = (content as? MarkFaceView)?.face, case .logo = face else { return false }
        return true
    }

    private var selectionRing: Color? {
        guard fill == .filled, logo else { return nil }
        return ink ?? appearance.color(set.primary)
    }

    private var ring: Color? {
        guard fill == .rest, size != .large else { return nil }
        return ink.map { $0.opacity(Tokens.Opacity.ringOnMark) } ?? appearance.color(set.line)
    }

    public var body: some View {
        let side = size.side
        content
            .typeStyle(size == .large ? Tokens.TextStyle.title : Tokens.TextStyle.mark)
            .lineLimit(1)
            .foregroundStyle(foreground)
            .frame(width: side, height: side)
            .background(outline.fill(background))
            .clipShape(outline)
            .ring(outline, ring)
            .overlay(outline.strokeBorder(selectionRing ?? .clear, lineWidth: CGFloat(Tokens.Size.selectionRingWidth)))
    }
}

extension Mark where Content == MarkFaceView {
    public init(_ face: MarkFace, size: MarkSize = .regular, shape: MarkOutline = .circle, fill: MarkFill = .rest, inverted: Bool = false,
                tone: KeyPath<Colors, ColorValue>? = nil, ink: Color? = nil) {
        self.init(size: size, shape: shape, fill: fill, inverted: inverted, tone: tone, ink: ink) { MarkFaceView(face: face) }
    }
}

public struct MarkFaceView: View {
    let face: MarkFace

    public init(face: MarkFace) {
        self.face = face
    }

    public var body: some View {
        switch face {
        case .text(let value): Text(verbatim: value)
        case .icon(let icon): Glyph(icon)
        case .path(let path): Glyph(path: path)
        case .logo(let logo): LogoFace(logo: logo)
        }
    }
}

struct LogoFace: View {
    @Environment(\.appearance) private var appearance
    let logo: ConnectorLogo

    private var inset: CGFloat {
        switch logo.kind {
        case .full: 0
        case .wide: CGFloat(Tokens.Spacing.step4)
        case .mark: (Raster.mark - CGFloat(Tokens.Size.icon)) / 2
        }
    }

    var body: some View {
        Group {
            if let image = NSImage(named: logo.resource) {
                Image(nsImage: image).resizable().scaledToFit()
            }
        }
        .padding(inset)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(logo.ground.map { Color(red: $0.red, green: $0.green, blue: $0.blue) } ?? appearance.color(\.sheet))
        .accessibilityHidden(true)
    }
}
