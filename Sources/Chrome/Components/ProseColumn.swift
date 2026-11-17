import Core
import Design
import SwiftUI

public struct ProseColumn: View {
    @Environment(\.appearance) private var appearance
    static let citeScheme = "cite"

    let prose: ProseText
    let ink: InkSet
    let field: KeyPath<Colors, ColorValue>
    let citations: Int
    let lit: Int?
    let cite: ((Int) -> Void)?
    let reveal: StreamReveal?

    public init(prose: ProseText, ink: InkSet = .lane, field: KeyPath<Colors, ColorValue> = \.well, citations: Int = 0, lit: Int? = nil,
                cite: ((Int) -> Void)? = nil, reveal: StreamReveal? = nil) {
        self.prose = prose
        self.ink = ink
        self.field = field
        self.citations = citations
        self.lit = lit
        self.cite = cite
        self.reveal = reveal
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: CGFloat(Tokens.Spacing.step8)) {
            ForEach(Array(prose.pieces.enumerated()), id: \.offset) { index, piece in
                self.piece(piece, reveal: index == prose.pieces.count - 1 ? reveal : nil)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .tint(appearance.color(ink.primary))
        .textSelection(.enabled)
        .environment(\.openURL, OpenURLAction { url in
            guard url.scheme == Self.citeScheme, let number = Int(url.host() ?? "") else { return .systemAction }
            cite?(number)
            return .handled
        })
    }

    @ViewBuilder
    private func piece(_ piece: ProsePiece, reveal: StreamReveal?) -> some View {
        switch piece {
        case .heading(let text):
            line(text, weight: .medium, reveal: reveal)
                .padding(.top, CGFloat(Tokens.Spacing.step4))
        case .paragraph(let text):
            line(text, reveal: reveal)
        case .bullets(let items):
            list(items, reveal: reveal) { _ in "\u{2022}" }
        case .numbered(let items):
            list(items, reveal: reveal) { index in String(index + 1) + "." }
        case .table(let header, let rows):
            table(header: header, rows: rows)
        case .quote(let text):
            line(text, tone: ink.secondary, reveal: reveal)
                .padding(.leading, CGFloat(Tokens.Spacing.step12))
                .overlay(alignment: .leading) {
                    Rectangle().fill(appearance.color(ink.line)).frame(width: CGFloat(Tokens.Size.hairline))
                }
        case .code(let text):
            Text(verbatim: text)
                .font(.system(size: CGFloat(Tokens.TextSize.small), design: .monospaced))
                .foregroundStyle(appearance.color(ink.primary))
                .modifier(Revealed(reveal: reveal))
                .fixedSize(horizontal: false, vertical: true)
                .padding(CGFloat(Tokens.Spacing.step8))
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: CGFloat(Tokens.Radius.row)).fill(appearance.color(field)))
        case .rule:
            Rectangle().fill(appearance.color(ink.line)).frame(height: CGFloat(Tokens.Size.hairline))
        }
    }

    private func line(_ text: String, weight: Font.Weight = .regular, tone: KeyPath<Colors, ColorValue>? = nil,
                      reveal: StreamReveal? = nil) -> some View {
        Text(cited(Self.inline(text)))
            .designText(tone ?? ink.primary, size: Tokens.TextSize.body, weight: weight)
            .modifier(Revealed(reveal: reveal))
            .lineHeight(Tokens.TextStyle.body.lineHeight, size: Tokens.TextStyle.body.size)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func list(_ items: [String], reveal: StreamReveal? = nil, mark: @escaping (Int) -> String) -> some View {
        VStack(alignment: .leading, spacing: CGFloat(Tokens.Spacing.step4)) {
            ForEach(Array(items.enumerated()), id: \.offset) { index, item in
                HStack(alignment: .firstTextBaseline, spacing: CGFloat(Tokens.Spacing.step8)) {
                    Text(verbatim: mark(index))
                        .designText(ink.tertiary, size: Tokens.TextSize.body)
                        .monospacedDigit()
                        .frame(minWidth: CGFloat(Tokens.Spacing.step12), alignment: .trailing)
                    line(item, reveal: index == items.count - 1 ? reveal : nil)
                }
            }
        }
    }

    private func table(header: [String], rows: [[String]]) -> some View {
        Grid(alignment: .leading, horizontalSpacing: CGFloat(Tokens.Spacing.step12), verticalSpacing: CGFloat(Tokens.Spacing.step4)) {
            GridRow {
                ForEach(Array(header.enumerated()), id: \.offset) { _, cell in
                    Text(cited(Self.inline(cell)))
                        .designText(ink.secondary, size: Tokens.TextSize.small, weight: .medium)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Rectangle().fill(appearance.color(ink.line)).frame(height: CGFloat(Tokens.Size.hairline)).gridCellUnsizedAxes(.horizontal)
            ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                GridRow {
                    ForEach(Array(row.enumerated()), id: \.offset) { _, cell in
                        Text(cited(Self.inline(cell)))
                            .designText(ink.primary, size: Tokens.TextSize.body)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
        .padding(CGFloat(Tokens.Spacing.step8))
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: CGFloat(Tokens.Radius.row)).fill(appearance.color(field)))
    }

    private func cited(_ styled: AttributedString) -> AttributedString {
        var styled = styled
        let plain = String(styled.characters)
        for found in ProseEngine.citations(in: plain).reversed() {
            let start = plain.distance(from: plain.startIndex, to: found.range.lowerBound)
            let lower = styled.characters.index(styled.startIndex, offsetBy: start)
            let upper = styled.characters.index(lower, offsetBy: plain.distance(from: found.range.lowerBound, to: found.range.upperBound))
            guard citations > 0, (1...citations).contains(found.number) else {
                styled.removeSubrange(lower..<upper)
                continue
            }
            var mark = AttributedString("\u{2009}" + String(found.number) + "\u{2009}")
            mark.font = .face(Tokens.TextSize.small, weight: Tokens.Weight.medium).monospacedDigit()
            mark.foregroundColor = appearance.color(ink.secondary)
            mark.backgroundColor = appearance.color(found.number == lit ? ink.line : field)
            if cite != nil { mark.link = URL(string: Self.citeScheme + "://" + String(found.number)) }
            styled.replaceSubrange(lower..<upper, with: mark)
        }
        return styled
    }

    static func inline(_ text: String) -> AttributedString {
        let options = AttributedString.MarkdownParsingOptions(interpretedSyntax: .inlineOnlyPreservingWhitespace,
                                                             failurePolicy: .returnPartiallyParsedIfPossible)
        var styled = (try? AttributedString(markdown: text, options: options)) ?? AttributedString(text)
        for run in styled.runs where run.link != nil {
            styled[run.range].underlineStyle = .single
        }
        return styled
    }
}

private struct Revealed: ViewModifier {
    let reveal: StreamReveal?

    func body(content: Content) -> some View {
        if let reveal {
            content.textRenderer(reveal)
        } else {
            content
        }
    }
}
