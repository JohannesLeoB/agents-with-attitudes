import AppKit
import Design
import SwiftUI

public enum FilePaperSize {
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
    let size: FilePaperSize

    public init(tag: String, picture: NSImage? = nil, size: FilePaperSize = .regular) {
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
