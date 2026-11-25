import Design
import SwiftUI

/// The row's name: emphasised, one line; faint for things not at hand.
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

/// The short fact at the row's right end, a date or a count; `alert` marks it in the signal ink while the row is not selected.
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

/// The line under the title: a preview or where the thing belongs; faint when it only says that something is missing.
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
