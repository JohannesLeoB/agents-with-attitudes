import AppKit
import CoreText
import Design
import SwiftUI

public enum Typeface {
    private final class Anchor {}

    private static let weightAxis = "wght".utf8.reduce(0) { $0 << UInt8.bitWidth | Int($1) }

    private static let ready: Bool = {
        guard let url = Bundle(for: Anchor.self).url(forResource: "Geist-VariableFont_wght", withExtension: "ttf") else { return false }
        return CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
    }()

    public static func font(size: Double, weight: Int) -> NSFont {
        _ = ready
        let size = CGFloat(size)
        if let family = Tokens.Family.text.first {
            let variation = NSFontDescriptor.AttributeName(rawValue: kCTFontVariationAttribute as String)
            let descriptor = NSFontDescriptor(fontAttributes: [.family: family, variation: [Self.weightAxis: weight]])
            if let font = NSFont(descriptor: descriptor, size: size), font.familyName == family { return font }
        }
        return NSFont.systemFont(ofSize: size, weight: systemWeight(weight))
    }

    public static func font(_ style: TypeStyle) -> NSFont {
        guard style.monospaced else { return font(size: style.size, weight: style.weight) }
        return NSFont.monospacedSystemFont(ofSize: CGFloat(style.size), weight: systemWeight(style.weight))
    }

    public static func font(size: Double, weight: Font.Weight) -> NSFont {
        font(size: size, weight: value(weight))
    }

    public static func draft(size: Double) -> NSFont {
        NSFont.systemFont(ofSize: CGFloat(size))
    }

    public static func spacing(size: Double, line: Double, face: NSFont? = nil) -> CGFloat {
        let face = face ?? font(size: size, weight: Tokens.Weight.regular)
        return max(0, CGFloat(line) - (face.ascender - face.descender + face.leading))
    }

    public static func width(_ text: String, size: Double, weight: Int) -> Double {
        Double((text as NSString).size(withAttributes: [.font: font(size: size, weight: weight)]).width)
    }

    public static func weight(_ value: Int) -> Font.Weight {
        let steps: [(value: Int, weight: Font.Weight)] = [(Tokens.Weight.light, .light), (Tokens.Weight.regular, .regular),
                                                          (Tokens.Weight.medium, .medium), (Tokens.Weight.semibold, .semibold),
                                                          (Tokens.Weight.bold, .bold)]
        return steps.min { abs($0.value - value) < abs($1.value - value) }?.weight ?? .regular
    }

    private static func value(_ weight: Font.Weight) -> Int {
        switch weight {
        case .light: Tokens.Weight.light
        case .medium: Tokens.Weight.medium
        case .semibold: Tokens.Weight.semibold
        default: Tokens.Weight.regular
        }
    }

    private static func systemWeight(_ value: Int) -> NSFont.Weight {
        switch value {
        case ..<Tokens.Weight.regular: .light
        case ..<Tokens.Weight.medium: .regular
        case ..<Tokens.Weight.semibold: .medium
        default: .semibold
        }
    }
}

extension Font {
    public static func face(_ size: Double, weight: Int = Tokens.Weight.regular) -> Font {
        Font(Typeface.font(size: size, weight: weight))
    }

    public static func face(_ style: TypeStyle) -> Font {
        Font(Typeface.font(style))
    }
}

private struct DesignText: ViewModifier {
    @Environment(\.appearance) private var appearance
    let tone: KeyPath<Colors, ColorValue>?
    let style: TypeStyle
    let line: Double?

    private var gap: CGFloat {
        let face = Typeface.font(style)
        return max(0, CGFloat(line ?? style.lineHeight) - (face.ascender - face.descender + face.leading))
    }

    @ViewBuilder
    func body(content: Content) -> some View {
        let styled = content
            .font(.face(style))
            .tracking(CGFloat(style.tracking * style.size))
            .lineSpacing(gap)
            .padding(.vertical, line == nil ? 0 : gap / 2)
        if let tone {
            styled.foregroundStyle(appearance.color(tone))
        } else {
            styled
        }
    }
}

extension View {
    public func designText(_ tone: KeyPath<Colors, ColorValue>? = \.ink, _ style: TypeStyle = Tokens.TextStyle.body, line: Double? = nil) -> some View {
        modifier(DesignText(tone: tone, style: style, line: line))
    }

    public func typeStyle(_ style: TypeStyle, line: Double? = nil) -> some View {
        modifier(DesignText(tone: nil, style: style, line: line))
    }
}
