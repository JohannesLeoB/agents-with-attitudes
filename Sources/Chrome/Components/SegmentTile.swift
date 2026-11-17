import Design
import SwiftUI

public enum SegmentFace: Hashable, Sendable {
    case door
    case sink
    case appliance
    case drawers(Int)
    case fitted([SegmentFill])
}

public enum SegmentFill: Hashable, Sendable {
    case drawers(Int)
    case open
    case shelves(Int)
    case appliance
}

public struct SegmentTile: View {
    @Environment(\.appearance) private var appearance
    let face: SegmentFace
    let label: Text
    let help: Text
    let selected: Bool
    let action: () -> Void

    public init(face: SegmentFace, label: Text, help: Text, selected: Bool, action: @escaping () -> Void) {
        self.face = face
        self.label = label
        self.help = help
        self.selected = selected
        self.action = action
    }

    public var body: some View {
        let stroke = CGFloat(Tokens.Size.segmentStroke)
        Button(action: action) {
            ZStack(alignment: .bottom) {
                front
                label
                    .designText(\.inkTertiary, size: Tokens.TextSize.small)
                    .lineLimit(1)
                    .padding(.horizontal, CGFloat(Tokens.Spacing.step4))
                    .padding(.bottom, CGFloat(Tokens.Spacing.step8))
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Rectangle().fill(selected ? appearance.color(\.selection) : appearance.color(\.lane)))
            .overlay(Rectangle().strokeBorder(appearance.color(\.ink), lineWidth: stroke))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(help)
        .accessibilityLabel(help)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .animation(appearance.ease(Tokens.Duration.hover), value: selected)
    }

    @ViewBuilder
    private var front: some View {
        let ink = appearance.color(\.ink)
        let stroke = CGFloat(Tokens.Size.segmentStroke)
        VStack(spacing: 0) {
            switch face {
            case .door:
                handle(ink)
            case .sink:
                sink(ink, stroke: stroke)
                handle(ink)
            case .appliance:
                Color.clear
                    .frame(height: CGFloat(Tokens.Size.segmentApplianceBand))
                    .overlay(alignment: .bottom) { Rectangle().fill(ink).frame(height: stroke) }
                Color.clear
            case .drawers(let count):
                ForEach(0..<max(count, 1), id: \.self) { index in
                    drawer(ink, stroke: stroke, last: index == count - 1)
                }
            case .fitted(let fills):
                ForEach(Array(fills.enumerated()), id: \.offset) { index, fill in
                    band(fill, ink: ink, stroke: stroke)
                        .overlay(alignment: .bottom) {
                            if index < fills.count - 1 { Rectangle().fill(ink).frame(height: stroke) }
                        }
                }
            }
        }
    }

    @ViewBuilder
    private func band(_ fill: SegmentFill, ink: Color, stroke: CGFloat) -> some View {
        switch fill {
        case .drawers(let count):
            VStack(spacing: 0) {
                ForEach(0..<max(count, 1), id: \.self) { index in
                    drawer(ink, stroke: stroke, last: index == max(count, 1) - 1)
                }
            }
            .frame(maxHeight: .infinity)
        case .open:
            Color.clear.frame(maxHeight: .infinity)
        case .shelves(let count):
            VStack(spacing: 0) {
                ForEach(0..<max(count, 1) + 1, id: \.self) { index in
                    Color.clear
                        .frame(maxHeight: .infinity)
                        .overlay(alignment: .bottom) {
                            if index < max(count, 1) {
                                Rectangle().fill(ink.opacity(Tokens.Opacity.segmentShelf)).frame(height: CGFloat(Tokens.Size.hairline))
                            }
                        }
                }
            }
            .frame(maxHeight: .infinity)
        case .appliance:
            Cross()
                .stroke(ink.opacity(Tokens.Opacity.segmentShelf), lineWidth: CGFloat(Tokens.Size.hairline))
                .frame(maxHeight: .infinity)
        }
    }

    private func handle(_ ink: Color) -> some View {
        Color.clear
            .overlay(alignment: .topTrailing) {
                RoundedRectangle(cornerRadius: CGFloat(Tokens.Size.hairline))
                    .fill(ink)
                    .frame(width: CGFloat(Tokens.Size.segmentHandleWidth), height: CGFloat(Tokens.Size.segmentHandleHeight))
                    .padding(.top, CGFloat(Tokens.Size.segmentHandleTop))
                    .padding(.trailing, CGFloat(Tokens.Size.segmentHandleSide))
            }
    }

    private func sink(_ ink: Color, stroke: CGFloat) -> some View {
        let radius = CGFloat(Tokens.Size.segmentSinkRadius)
        let shape = UnevenRoundedRectangle(topLeadingRadius: 0, bottomLeadingRadius: radius, bottomTrailingRadius: radius, topTrailingRadius: 0)
        return GeometryReader { proxy in
            shape
                .strokeBorder(ink, lineWidth: stroke)
                .frame(width: proxy.size.width * CGFloat(Tokens.Ratio.segmentSinkWidth), height: CGFloat(Tokens.Size.segmentSinkHeight))
                .frame(maxWidth: .infinity)
        }
        .frame(height: CGFloat(Tokens.Size.segmentSinkHeight))
        .padding(.top, CGFloat(Tokens.Size.segmentSinkTop))
    }

    private func drawer(_ ink: Color, stroke: CGFloat, last: Bool) -> some View {
        GeometryReader { proxy in
            RoundedRectangle(cornerRadius: CGFloat(Tokens.Size.hairline))
                .fill(ink)
                .frame(width: proxy.size.width * CGFloat(Tokens.Ratio.segmentDrawerHandle), height: CGFloat(Tokens.Size.segmentDrawerHandleHeight))
                .frame(maxWidth: .infinity)
                .padding(.top, CGFloat(Tokens.Size.segmentDrawerHandleTop))
        }
        .frame(maxHeight: .infinity)
        .overlay(alignment: .bottom) {
            if !last { Rectangle().fill(ink).frame(height: stroke) }
        }
    }
}

struct Cross: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.move(to: CGPoint(x: rect.maxX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        return path
    }
}
