import AppKit
import Chrome
import Core
import Design
import Hub
import SwiftUI

struct SettingsTile: View {
    @Environment(\.appearance) private var appearance
    let name: LocalizedStringKey
    let initial: String
    let logo: IntegrationLogo?
    let sub: String?
    let bad: Bool
    let selected: Bool
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: CGFloat(Tokens.Radius.row))
        let lift = hovering ? CGFloat(Tokens.Size.tileHoverLift) : 0
        let height = CGFloat(Tokens.Size.settingsTileHeight)
        let ink = InkSet.of(selected)
        Button(action: action) {
            VStack(alignment: .leading, spacing: 0) {
                badge
                Spacer(minLength: 0)
                VStack(alignment: .leading, spacing: CGFloat(Tokens.Spacing.step2)) {
                    Text(name, bundle: appearance.bundle)
                        .lineLimit(1)
                        .font(.face(Tokens.TextSize.body, weight: Tokens.Weight.medium))
                        .foregroundStyle(appearance.color(ink.primary))
                    if let sub {
                        appearance.text(sub)
                            .lineLimit(1)
                            .font(.face(Tokens.TextSize.small))
                            .foregroundStyle(appearance.color(selected ? ink.primary : (bad ? \.signal : \.inkTertiary)))
                    } else {
                        Color.clear.frame(height: 0)
                    }
                }
            }
            .padding(CGFloat(Tokens.Spacing.step12))
            .frame(maxWidth: .infinity, minHeight: height, maxHeight: height, alignment: .topLeading)
            .background(shape.fill(selected ? appearance.color(\.inverse) : appearance.color(\.well)))
            .background {
                if hovering, let layer = Shadows.overviewHoverLight.first {
                    shape.inset(by: CGFloat(-layer.spread))
                        .fill(appearance.paint(layer.color))
                        .blur(radius: CGFloat(layer.blur / 2))
                        .offset(x: CGFloat(layer.x), y: CGFloat(layer.y))
                }
            }
            .offset(y: -lift)
            .contentShape(shape)
        }
        .buttonStyle(PressScaleButtonStyle(scale: Tokens.Scale.pressTile))
        .help(Text(name, bundle: appearance.bundle))
        .onHover { hovering = $0 }
        .animation(appearance.ease(Tokens.Duration.hover), value: hovering)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private var badge: some View {
        let side = CGFloat(Tokens.Spacing.step44)
        let shape = RoundedRectangle(cornerRadius: CGFloat(Tokens.Radius.row))
        let image = logo?.image
        return ZStack {
            if let logo, let image {
                let logoSide = logo.side(field: Tokens.Spacing.step44, mark: Tokens.Spacing.step24)
                shape.fill(appearance.color(logo.ground))
                Image(nsImage: image)
                    .resizable()
                    .scaledToFit()
                    .frame(width: logoSide, height: logoSide)
            } else {
                Text(verbatim: initial)
                    .font(.face(Tokens.TextSize.title, weight: Tokens.Weight.medium))
                    .tracking(CGFloat(Tokens.Tracking.mark * Tokens.TextSize.title))
                    .foregroundStyle(appearance.color(InkSet.of(selected).primary))
            }
        }
        .frame(width: side, height: side)
        .clipShape(shape)
        .ring(shape, image == nil ? appearance.color(selected ? \.onInverse : \.lineStrong) : nil)
    }
}

struct IntegrationHero: View {
    @Environment(\.appearance) private var appearance
    let info: IntegrationInfo

    var body: some View {
        let name = appearance.string(info.nameKey)
        CardHero(title: name, sub: appearance.text(info.useKey), mark: String(name.prefix(1)), logo: info.logo)
    }
}

struct CardHero: View {
    @Environment(\.appearance) private var appearance
    let title: String
    let sub: Text
    let mark: String
    var logo: IntegrationLogo?

    var body: some View {
        let side = CGFloat(Tokens.Spacing.step56)
        let shape = RoundedRectangle(cornerRadius: CGFloat(Tokens.Radius.contextMenu))
        HStack(spacing: CGFloat(Tokens.Spacing.step16)) {
            ZStack {
                if let logo, let image = logo.image {
                    shape.fill(appearance.color(logo.ground))
                    let logoSide = logo.side(field: Tokens.Spacing.step56, mark: Tokens.Spacing.step32)
                    Image(nsImage: image)
                        .resizable()
                        .scaledToFit()
                        .frame(width: logoSide, height: logoSide)
                } else {
                    shape.fill(appearance.color(\.well))
                    Text(verbatim: mark)
                        .typeStyle(Tokens.TextStyle.title)
                        .foregroundStyle(appearance.color(\.ink))
                }
            }
            .frame(width: side, height: side)
            .clipShape(shape)
            VStack(alignment: .leading, spacing: CGFloat(Tokens.Spacing.step2)) {
                Text(verbatim: title)
                    .font(.face(Tokens.TextSize.title, weight: Tokens.Weight.medium))
                    .lineHeight(Tokens.LineHeight.heading, size: Tokens.TextSize.title)
                    .foregroundStyle(appearance.color(\.ink))
                    .lineLimit(1)
                sub
                    .typeStyle(Tokens.TextStyle.caption)
                    .foregroundStyle(appearance.color(\.inkTertiary))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.top, CGFloat(Tokens.Spacing.step4))
        .padding(.horizontal, CGFloat(Tokens.Spacing.step16))
        .padding(.bottom, CGFloat(Tokens.Spacing.step12))
    }
}

extension IntegrationLogo {
    var image: NSImage? { NSImage(named: resource) }

    var ground: KeyPath<Colors, ColorValue> {
        switch resource {
        case "claude": \.claudeClay
        case "sevdesk": \.sevdeskRed
        case "clockodo": \.clockodoBlue
        case "dhl": \.dhlYellow
        default: \.sheet
        }
    }

    func side(field: Double, mark: Double) -> CGFloat {
        switch kind {
        case .full: CGFloat(field)
        case .wide: CGFloat(field - Tokens.Spacing.step8)
        case .mark: CGFloat(mark)
        }
    }
}

extension LinkState {
    var connection: ConnectionState {
        switch self {
        case .connected: .connected
        case .connecting: .connecting
        case .working: .working
        case .notConnected: .notConnected
        case .failed: .failed
        case .unreadable: .unreadable
        }
    }
}
