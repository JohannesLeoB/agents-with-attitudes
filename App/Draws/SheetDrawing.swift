import Chrome
import Design
import Draws
import SwiftUI

struct SheetDrawing: View {
    let sheet: Sheet
    let unit: Double
    var pick: ((String) -> Void)?

    var body: some View {
        Canvas { context, _ in
            context.withCGContext { cg in
                cg.scaleBy(x: CGFloat(unit), y: CGFloat(unit))
                SheetExporter.draw(sheet, in: cg)
            }
        }
        .frame(width: CGFloat(sheet.width * unit), height: CGFloat(sheet.height * unit))
        .contentShape(Rectangle())
        .onTapGesture { location in
            guard let pick, unit > 0, let id = sheet.pick(at: CGPoint(x: Double(location.x) / unit, y: Double(location.y) / unit)) else { return }
            pick(id)
        }
    }

    static func tone(_ value: ColorValue) -> String {
        PlanEngine.tone(red: value.red, green: value.green, blue: value.blue)
    }

    static let ladder: [KeyPath<Colors, ColorValue>] = [\.sheet, \.sheetWell, \.sheetLine, \.sheetLineStrong, \.handle]

    static let paper = Appearance(dark: false, still: true)

    static var accents: [ColorValue] {
        [paper.colors.signal, paper.moods.apricot, paper.moods.coral, paper.colors.sheetInk]
    }

    static func defaults(_ setup: DrawingSetup, _ packs: DrawingPacks) -> DrawingStyle? {
        guard let iso = packs.ci?.iso else { return nil }
        let colors = paper.colors
        return DrawingStyle(look: setup.look, iso: iso, faces: [colors.sheetWell, colors.sheetLineStrong, colors.sheetLine].map(tone),
                            accentColor: tone(colors.signal))
    }

    static func current(_ draws: DrawsState) -> DrawingStyle? {
        draws.style ?? defaults(draws.setup, draws.packs)
    }

    static var fonts: SheetFonts {
        SheetFonts(sans: Tokens.Family.text.first ?? "")
    }
}
