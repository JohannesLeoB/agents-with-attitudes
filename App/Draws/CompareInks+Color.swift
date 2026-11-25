import AppKit
import Design
import Draws
import SwiftUI

@MainActor
extension CompareInks {
    var olderValue: ColorValue { Self.value(older) ?? SheetDrawing.paper.colors.sheetOlder }
    var newerValue: ColorValue { Self.value(newer) ?? SheetDrawing.paper.colors.sheetNewer }

    func value(_ tone: LayerTone) -> ColorValue? {
        switch tone {
        case .older: olderValue
        case .newer: newerValue
        default: nil
        }
    }

    static func binding(_ tone: LayerTone, _ draws: DrawsState) -> Binding<Color>? {
        guard tone == .older || tone == .newer else { return nil }
        return Binding(
            get: { color(draws.compareInks.value(tone) ?? SheetDrawing.paper.colors.sheetInk) },
            set: { picked in
                guard let hex = hex(picked) else { return }
                if tone == .older { draws.compareInks.older = hex } else { draws.compareInks.newer = hex }
            })
    }

    static func own(_ tone: LayerTone, _ draws: DrawsState) -> Bool? {
        switch tone {
        case .older: draws.compareInks.older != nil
        case .newer: draws.compareInks.newer != nil
        default: nil
        }
    }

    static func reset(_ tone: LayerTone, _ draws: DrawsState) {
        if tone == .older { draws.compareInks.older = nil } else if tone == .newer { draws.compareInks.newer = nil }
    }

    static func color(_ value: ColorValue) -> Color {
        Color(red: value.red, green: value.green, blue: value.blue)
    }

    private static func value(_ hex: String?) -> ColorValue? {
        hex.flatMap(HexColor.parse).map { ColorValue($0.red, $0.green, $0.blue, 1) }
    }

    private static func hex(_ color: Color) -> String? {
        guard let srgb = NSColor(color).usingColorSpace(.sRGB) else { return nil }
        return HexColor.format(red: srgb.redComponent, green: srgb.greenComponent, blue: srgb.blueComponent)
    }
}
