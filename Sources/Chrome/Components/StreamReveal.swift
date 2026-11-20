import Core
import Design
import SwiftUI

public struct StreamReveal: TextRenderer {
    let fades: [Double]
    let caret: Color?

    public init(fades: [Double], caret: Color?) {
        self.fades = fades
        self.caret = caret
    }

    public var displayPadding: EdgeInsets {
        let room = CGFloat(Tokens.Size.wordInBlur + Tokens.Size.wordInLift)
        return EdgeInsets(top: room, leading: room, bottom: room, trailing: room + CGFloat(Tokens.Spacing.step4))
    }

    public func draw(layout: Text.Layout, in context: inout GraphicsContext) {
        let total = layout.reduce(0) { sum, line in line.reduce(sum) { $0 + $1.count } }
        var index = 0
        var end: CGRect?
        for line in layout {
            for run in line {
                defer { end = run.typographicBounds.rect }
                guard total - index - run.count < fades.count else {
                    context.draw(run)
                    index += run.count
                    continue
                }
                for slice in run {
                    let back = total - index - 1
                    index += 1
                    guard back < fades.count, fades[back] < 1 else {
                        context.draw(slice)
                        continue
                    }
                    let shown = fades[back]
                    var copy = context
                    copy.opacity = shown
                    copy.translateBy(x: 0, y: CGFloat(Tokens.Size.wordInLift * (1 - shown)))
                    copy.addFilter(.blur(radius: CGFloat(Tokens.Size.wordInBlur * (1 - shown))))
                    copy.draw(slice)
                }
            }
        }
        guard let caret, let end else { return }
        let width = CGFloat(Tokens.Size.caret)
        let bar = CGRect(x: end.maxX + width, y: end.minY, width: width, height: end.height)
        context.fill(Path(roundedRect: bar, cornerRadius: CGFloat(Tokens.Radius.stroke)), with: .color(caret))
    }
}
