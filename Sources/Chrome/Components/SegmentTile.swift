import Design
import SwiftUI

public enum SegmentFace: Hashable, Sendable {
    case door
    case sink
    case appliance
    case drawers(Int)
    case fitted([SegmentFill])
    case leaves([SegmentLeaf])
}

public enum SegmentLeafKind: Hashable, Sendable {
    case door
    case glass
    case drawer
    case appliance
}

public enum SegmentHinge: Hashable, Sendable {
    case left
    case right
}

public struct SegmentLeaf: Hashable, Sendable {
    public let frame: CGRect
    public let kind: SegmentLeafKind
    public let hinge: SegmentHinge?

    public init(frame: CGRect, kind: SegmentLeafKind, hinge: SegmentHinge? = nil) {
        self.frame = frame
        self.kind = kind
        self.hinge = hinge
    }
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
                    .designText(\.inkTertiary, Tokens.TextStyle.caption)
                    .lineLimit(1)
                    .padding(.horizontal, CGFloat(Tokens.Spacing.step4))
                    .background(Rectangle().fill(selected ? appearance.color(\.selection) : appearance.color(\.lane)))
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
                let rows = max(count, 1)
                ForEach(0..<rows, id: \.self) { index in
                    drawer(ink, stroke: stroke, last: index == rows - 1)
                }
            case .leaves(let leaves):
                ZStack {
                    LeafShape(leaves: leaves, part: .glass).fill(ink.opacity(Tokens.Opacity.segmentShelf))
                    LeafShape(leaves: leaves, part: .outline).stroke(ink, lineWidth: stroke)
                    LeafShape(leaves: leaves, part: .detail).stroke(ink.opacity(Tokens.Opacity.segmentShelf), lineWidth: CGFloat(Tokens.Size.hairline))
                    LeafShape(leaves: leaves, part: .grip).stroke(ink, lineWidth: stroke)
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
                let rows = max(count, 1)
                ForEach(0..<rows, id: \.self) { index in
                    drawer(ink, stroke: stroke, last: index == rows - 1)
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

struct LeafShape: Shape {
    enum Layer {
        case outline
        case detail
        case grip
        case glass
    }

    let leaves: [SegmentLeaf]
    let part: Layer

    func path(in rect: CGRect) -> Path {
        var path = Path()
        for leaf in leaves {
            let box = CGRect(x: rect.minX + leaf.frame.minX * rect.width, y: rect.minY + leaf.frame.minY * rect.height,
                             width: leaf.frame.width * rect.width, height: leaf.frame.height * rect.height)
            switch part {
            case .outline:
                path.addRect(box)
            case .glass:
                if leaf.kind == .glass { path.addRect(box.insetBy(dx: box.width * Tokens.Ratio.planInset, dy: box.height * Tokens.Ratio.planInset)) }
            case .detail:
                Self.detail(leaf, in: box, into: &path)
            case .grip:
                Self.grip(leaf, in: box, into: &path)
            }
        }
        return path
    }

    static func detail(_ leaf: SegmentLeaf, in box: CGRect, into path: inout Path) {
        switch leaf.kind {
        case .door, .glass:
            guard let hinge = leaf.hinge else { return }
            let far = hinge == .left ? box.maxX : box.minX
            let near = hinge == .left ? box.minX : box.maxX
            path.move(to: CGPoint(x: far, y: box.minY))
            path.addLine(to: CGPoint(x: near, y: box.midY))
            path.addLine(to: CGPoint(x: far, y: box.maxY))
        case .appliance:
            path.move(to: CGPoint(x: box.minX, y: box.minY))
            path.addLine(to: CGPoint(x: box.maxX, y: box.maxY))
            path.move(to: CGPoint(x: box.maxX, y: box.minY))
            path.addLine(to: CGPoint(x: box.minX, y: box.maxY))
        case .drawer:
            break
        }
    }

    static func grip(_ leaf: SegmentLeaf, in box: CGRect, into path: inout Path) {
        switch leaf.kind {
        case .drawer:
            let grip = box.width * Tokens.Ratio.segmentDrawerHandle
            let y = box.minY + min(box.height * Tokens.Ratio.planDrawerGrip, CGFloat(Tokens.Size.segmentDrawerHandleTop))
            path.move(to: CGPoint(x: box.midX - grip / 2, y: y))
            path.addLine(to: CGPoint(x: box.midX + grip / 2, y: y))
        case .door, .glass:
            guard let hinge = leaf.hinge else { return }
            let inset = box.width * Tokens.Ratio.planInset
            let x = hinge == .left ? box.maxX - inset : box.minX + inset
            let y = box.minY + box.height * Tokens.Ratio.planInset
            path.move(to: CGPoint(x: x, y: y))
            path.addLine(to: CGPoint(x: x, y: y + box.height * Tokens.Ratio.planHandle))
        case .appliance:
            break
        }
    }
}
