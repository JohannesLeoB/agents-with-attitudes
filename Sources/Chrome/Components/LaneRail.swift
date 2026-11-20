import Design
import Shell
import SwiftUI

public struct RailMark: Identifiable {
    public let id: String
    let face: MarkFace
    let help: Text
    let selected: Bool
    let dot: Bool
    let accent: Bool
    public let count: String?
    let action: () -> Void

    public init(id: String, face: MarkFace, help: Text, selected: Bool, dot: Bool = false, accent: Bool = false, count: String? = nil,
                action: @escaping () -> Void) {
        self.id = id
        self.face = face
        self.help = help
        self.selected = selected
        self.dot = dot
        self.accent = accent
        self.count = count
        self.action = action
    }
}

public struct LaneRail: View {
    let marks: [RailMark]

    public init(marks: [RailMark]) {
        self.marks = marks
    }

    public static func room(height: Double) -> Int {
        max(1, Int((height - Tokens.Size.stripReserveTop - Tokens.Size.stripReserveBottom) / Tokens.Size.rowHeight))
    }

    public var body: some View {
        VStack(spacing: 0) {
            ForEach(marks.filter { !$0.accent }) { mark in
                RailButton(mark: mark)
            }
            Spacer(minLength: 0)
            ForEach(marks.filter(\.accent)) { mark in
                RailButton(mark: mark)
            }
        }
        .padding(.vertical, (Raster.head - Raster.row) / 2)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }
}

private struct RailButton: View {
    let mark: RailMark

    var body: some View {
        let lit = mark.accent || mark.selected
        Button(action: mark.action) {
            VStack(spacing: 0) {
                Mark(mark.face, fill: lit ? .filled : .rest, tone: \.inkSecondary)
                    .overlay(alignment: .topTrailing) {
                        if mark.dot { AlertDot(tone: \.ink, backdrop: \.lane) }
                    }
                    .frame(height: Raster.row)
                if let count = mark.count {
                    Counter(value: count, tone: \.inkSecondary)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(mark.help)
        .accessibilityLabel(mark.help)
        .accessibilityAddTraits(mark.selected ? .isSelected : [])
    }
}
