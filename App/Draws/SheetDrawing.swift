import Chrome
import Design
import Draws
import SwiftUI

struct SheetDrawing: View {
    let sheet: Sheet
    let unit: Double

    var body: some View {
        Canvas { context, _ in
            context.withCGContext { cg in
                cg.scaleBy(x: CGFloat(unit), y: CGFloat(unit))
                SheetExporter.draw(sheet, in: cg)
            }
        }
        .frame(width: CGFloat(sheet.width * unit), height: CGFloat(sheet.height * unit))
    }

    static func tone(_ value: ColorValue) -> String {
        PlanEngine.tone(red: value.red, green: value.green, blue: value.blue)
    }

    static func style(_ packs: DrawingPacks, _ appearance: Appearance) -> IsoStyle? {
        guard var style = packs.ci?.iso else { return nil }
        let colors = appearance.colors
        style.faces = [colors.sheetWell, colors.sheetLineStrong, colors.sheetLine].map(tone)
        style.accentColor = tone(colors.signal)
        return style
    }

    static var fonts: SheetFonts {
        SheetFonts(sans: Tokens.Family.text.first ?? "")
    }

    static func look(_ setup: DrawingSetup) -> ViewSpec {
        ViewSpec(kind: .iso, azimuth: setup.look.azimuth, elevation: setup.look.tilt)
    }
}
