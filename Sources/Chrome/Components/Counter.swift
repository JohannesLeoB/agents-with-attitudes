import AppKit
import Core
import Design
import Shell
import SwiftUI

public struct Counter: View {
    @Environment(\.appearance) private var appearance
    let value: String
    let tone: KeyPath<Colors, ColorValue>
    let ringTone: KeyPath<Colors, ColorValue>?

    public init(value: String, tone: KeyPath<Colors, ColorValue> = \.inkTertiary, ringTone: KeyPath<Colors, ColorValue>? = nil) {
        self.value = value
        self.tone = tone
        self.ringTone = ringTone
    }

    public var body: some View {
        let ringed = ringTone != nil
        let side = CGFloat(ringed ? Tokens.Size.chipHeight : Tokens.Size.controlHeightSmall)
        Text(verbatim: value)
            .typeStyle(Tokens.TextStyle.caption)
            .lineHeight(Tokens.LineHeight.counter * Tokens.TextStyle.caption.size, size: Tokens.TextStyle.caption.size)
            .monospacedDigit()
            .lineLimit(1)
            .fixedSize()
            .foregroundStyle(appearance.color(tone))
            .padding(.horizontal, CGFloat(ringed ? Tokens.Spacing.step8 : Tokens.Spacing.step4))
            .frame(minWidth: side, minHeight: side, maxHeight: side)
            .ring(Capsule(), ringTone.map { appearance.color($0) })
    }
}
