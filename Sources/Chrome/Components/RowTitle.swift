import Design
import SwiftUI

public struct RowTitle: View {
    @Environment(\.rowSelected) private var selected
    let text: Text
    let truncation: Text.TruncationMode
    let help: Text?
    let faint: Bool

    public init(_ text: Text, truncation: Text.TruncationMode = .tail, help: Text? = nil, faint: Bool = false) {
        self.text = text
        self.truncation = truncation
        self.help = help
        self.faint = faint
    }

    public var body: some View {
        let ink = InkSet.of(selected)
        let styled = text
            .designText(faint ? ink.tertiary : ink.primary, Tokens.TextStyle.bodyEmphasis)
            .lineLimit(1)
            .truncationMode(truncation)
        if let help { styled.help(help) } else { styled }
    }
}

public struct RowMeta: View {
    @Environment(\.rowSelected) private var selected
    let text: Text
    let alert: Bool

    public init(_ text: Text, alert: Bool = false) {
        self.text = text
        self.alert = alert
    }

    public var body: some View {
        text
            .designText(alert && !selected ? \.signal : InkSet.of(selected).tertiary, Tokens.TextStyle.caption)
            .monospacedDigit()
            .lineLimit(1)
            .fixedSize()
    }
}

public struct RowLine: View {
    @Environment(\.rowSelected) private var selected
    let text: Text
    let truncation: Text.TruncationMode
    let faint: Bool

    public init(_ text: Text, truncation: Text.TruncationMode = .tail, faint: Bool = false) {
        self.text = text
        self.truncation = truncation
        self.faint = faint
    }

    public var body: some View {
        let ink = InkSet.of(selected)
        text
            .designText(faint ? ink.tertiary : ink.secondary, Tokens.TextStyle.bodyLight)
            .lineLimit(1)
            .truncationMode(truncation)
            .frame(height: Raster.line, alignment: .leading)
    }
}
