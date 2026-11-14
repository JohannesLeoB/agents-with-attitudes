import SwiftUI
import AppKit
import CoreText

typealias RGBA = (Double, Double, Double, Double)

func themed(_ light: RGBA, _ dark: RGBA) -> Color {
    Color(nsColor: NSColor(name: nil) { appearance in
        let isDark = appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
        let value = isDark ? dark : light
        return NSColor(srgbRed: value.0, green: value.1, blue: value.2, alpha: value.3)
    })
}

enum AlfaFonts {
    static func register() {
        guard let urls = Bundle.main.urls(forResourcesWithExtension: "ttf", subdirectory: "Fonts") else { return }
        for url in urls {
            CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        }
    }
}

extension Font {
    static func alfa(_ size: CGFloat, weight: Int = Tok.Weight.regular) -> Font {
        let name: String
        switch weight {
        case ..<350: name = "Geist-Light"
        case 350..<450: name = "Geist-Regular"
        default: name = "Geist-Medium"
        }
        return .custom(name, size: size)
    }

    static var alfaBody: Font { alfa(Tok.Typo.sizeBody) }
    static var alfaBodyMedium: Font { alfa(Tok.Typo.sizeBody, weight: Tok.Weight.medium) }
    static var alfaSmall: Font { alfa(Tok.Typo.sizeSmall) }
    static var alfaSmallMedium: Font { alfa(Tok.Typo.sizeSmall, weight: Tok.Weight.medium) }
    static var alfaTitle: Font { alfa(Tok.Typo.sizeTitle, weight: Tok.Weight.medium) }
}

extension Animation {
    static var alfaHover: Animation { .easeOut(duration: Tok.Motion.hover) }
    static var alfaLane: Animation { .easeInOut(duration: Tok.Motion.lane) }
}

struct LaneBackground: ViewModifier {
    func body(content: Content) -> some View {
        content
            .background(Tok.C.lane, in: RoundedRectangle(cornerRadius: Tok.Radius.lane, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: Tok.Radius.lane, style: .continuous)
                .strokeBorder(Tok.C.line, lineWidth: Tok.Size.hairline))
            .clipShape(RoundedRectangle(cornerRadius: Tok.Radius.lane, style: .continuous))
    }
}

struct FloatShadow<S: InsettableShape>: ViewModifier {
    let shape: S
    private let ring = themed((0, 0, 0, 0.08), (1, 1, 1, 0.10))
    private let drop = themed((0, 0, 0, 0.10), (0, 0, 0, 0.5))

    func body(content: Content) -> some View {
        content
            .overlay(shape.strokeBorder(ring, lineWidth: Tok.Size.hairline))
            .shadow(color: drop, radius: Tok.Space.step12, y: Tok.Space.step8)
    }
}

extension View {
    func floatShadow<S: InsettableShape>(_ shape: S) -> some View { modifier(FloatShadow(shape: shape)) }

    func laneBackground() -> some View { modifier(LaneBackground()) }

    func cardBackground(fill: Color = Tok.C.well) -> some View {
        background(fill, in: RoundedRectangle(cornerRadius: Tok.Radius.card, style: .continuous))
    }

    func invertedRow(selected: Bool, hovering: Bool = false) -> some View {
        background(
            RoundedRectangle(cornerRadius: Tok.Radius.row, style: .continuous)
                .fill(selected ? Tok.C.inv : (hovering ? Tok.C.hover : Color.clear))
        )
    }

    func rowBackground(selected: Bool, hovering: Bool = false) -> some View {
        background(
            RoundedRectangle(cornerRadius: Tok.Radius.row, style: .continuous)
                .fill(selected ? Tok.C.sel : (hovering ? Tok.C.hover : Color.clear))
        )
    }
}
