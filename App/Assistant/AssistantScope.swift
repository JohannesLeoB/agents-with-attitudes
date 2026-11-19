import AppKit
import Assistant
import Chrome
import Core
import Design
import Shell
import SwiftUI

struct AssistantScope: View {
    @Environment(\.appearance) private var appearance
    let open: () -> Void
    let fresh: () -> Void

    var body: some View {
        HStack(spacing: CGFloat(Tokens.Spacing.step8)) {
            TextButton(label: appearance.text("shell.assistantScope.open"), kind: .inverse, size: .compact, action: open) {
                Glyph(.expand, size: SheetValues.smallIcon)
            }
            Spacer(minLength: 0)
            SymbolButton(help: appearance.string("shell.symbolButton.assistantNew.tooltip"), glyph: .compose, tone: nil, hoverTone: nil, ringed: false,
                         hover: .fill, hoverFill: \.inverseHot, pressed: false, action: fresh)
        }
        .typeStyle(Tokens.TextStyle.caption)
        .foregroundStyle(appearance.color(\.onInverseTertiary))
        .padding(.leading, CGFloat(Tokens.Spacing.step4))
        .padding(.trailing, CGFloat(Tokens.Spacing.step4))
        .frame(height: CGFloat(Tokens.Size.assistantScopeHeight))
    }
}
