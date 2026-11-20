import Design
import SwiftUI

public struct ValueText: View {
    @Environment(\.appearance) private var appearance
    let text: Text
    let tone: KeyPath<Colors, ColorValue>
    let compact: Bool
    let truncation: Text.TruncationMode

    public init(text: Text, tone: KeyPath<Colors, ColorValue> = \.inkSecondary, compact: Bool = false,
                truncation: Text.TruncationMode = .tail) {
        self.text = text
        self.tone = tone
        self.compact = compact
        self.truncation = truncation
    }

    public var body: some View {
        text
            .lineLimit(1)
            .truncationMode(truncation)
            .help(text)
            .font(.face(compact ? SheetValues.compactValueSize : Tokens.TextSize.body))
            .foregroundStyle(appearance.color(tone))
    }
}
