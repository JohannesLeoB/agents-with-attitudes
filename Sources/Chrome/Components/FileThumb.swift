import AppKit
import Design
import SwiftUI

public enum FileThumbSize {
    case regular
    case compact

    var paper: Double {
        switch self {
        case .regular: Tokens.Size.filePaperHeight
        case .compact: Tokens.Size.filePaperCompactHeight
        }
    }
}

public struct FilePaper: View {
    @Environment(\.appearance) private var appearance
    let tag: String
    let picture: NSImage?
    let size: FileThumbSize

    public init(tag: String, picture: NSImage? = nil, size: FileThumbSize = .regular) {
        self.tag = tag
        self.picture = picture
        self.size = size
    }

    public var body: some View {
        let outline = RoundedRectangle(cornerRadius: CGFloat(Tokens.Radius.notice))
        ZStack(alignment: .bottomLeading) {
            outline.fill(appearance.color(\.sheet))
            if let picture {
                Image(nsImage: picture)
                    .resizable()
                    .scaledToFill()
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                    .clipped()
            }
            if !tag.isEmpty {
                Text(verbatim: tag)
                    .designText(\.sheet, size: Tokens.TextSize.small, weight: .medium)
                    .lineLimit(1)
                    .padding(.horizontal, CGFloat(Tokens.Spacing.step4))
                    .frame(height: CGFloat(Tokens.Size.fileTagHeight))
                    .background(RoundedRectangle(cornerRadius: CGFloat(Tokens.Radius.field)).fill(appearance.color(\.sheetInk)))
                    .padding(CGFloat(Tokens.Spacing.step4))
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: CGFloat(size.paper))
        .clipShape(outline)
        .ring(outline, appearance.color(\.sheetLineStrong))
        .accessibilityHidden(true)
    }
}

public struct FileThumb: View {
    @Environment(\.appearance) private var appearance
    let name: String
    let detail: String
    let tag: String
    let picture: NSImage?
    let size: FileThumbSize
    let selected: Bool
    let inverted: Bool
    let action: () -> Void
    @State private var hovering = false

    public init(name: String, detail: String = "", tag: String, picture: NSImage? = nil, size: FileThumbSize = .regular, selected: Bool = false,
                inverted: Bool = false, action: @escaping () -> Void) {
        self.name = name
        self.detail = detail
        self.tag = tag
        self.picture = picture
        self.size = size
        self.selected = selected
        self.inverted = inverted
        self.action = action
    }

    public var body: some View {
        let ink = InkSet.of(inverted)
        let outline = RoundedRectangle(cornerRadius: CGFloat(Tokens.Radius.row))
        Button(action: action) {
            VStack(alignment: .leading, spacing: CGFloat(Tokens.Spacing.step4)) {
                FilePaper(tag: tag, picture: picture, size: size)
                Text(verbatim: name)
                    .designText(ink.primary, size: Tokens.TextSize.small, weight: .medium)
                    .lineLimit(1)
                    .truncationMode(.middle)
                if !detail.isEmpty {
                    Text(verbatim: detail)
                        .designText(ink.tertiary, size: Tokens.TextSize.small)
                        .lineLimit(1)
                }
            }
            .padding(CGFloat(Tokens.Spacing.step4))
            .frame(width: CGFloat(Tokens.Size.fileThumbWidth), alignment: .leading)
            .background(outline.fill(hovering || selected ? appearance.color(inverted ? \.inverseHot : \.hover) : Color.clear))
            .overlay(outline.strokeBorder(selected ? appearance.color(ink.primary) : Color.clear, lineWidth: CGFloat(Tokens.Size.selectionRingWidth)))
            .contentShape(outline)
        }
        .buttonStyle(PressScaleButtonStyle(scale: Tokens.Scale.pressTile))
        .onHover { hovering = $0 }
        .animation(appearance.ease(Tokens.Duration.hover), value: hovering)
        .help(Text(verbatim: detail.isEmpty ? name : name + " \u{00B7} " + detail))
        .accessibilityLabel(Text(verbatim: name))
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}
